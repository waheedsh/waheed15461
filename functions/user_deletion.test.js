const assert = require('node:assert/strict');
const test = require('node:test');

const { createDeleteUserAccountHandler } = require('./user_deletion');

class TestHttpsError extends Error {
  constructor(code, message, details) {
    super(message);
    this.code = code;
    this.details = details;
  }
}

function createHarness({
  callerRole = 'admin',
  targetRole = 'customer',
  targetProfileExists = true,
  authAccountExists = true,
  failAuthDeletion = false,
  failProfileDeletion = false,
} = {}) {
  const calls = [];
  const profiles = new Map([
    ['admin-uid', { role: callerRole }],
    ...(targetProfileExists ? [['target-uid', { role: targetRole }]] : []),
  ]);
  let targetAuthExists = authAccountExists;
  let shouldFailProfileDeletion = failProfileDeletion;

  const firestore = {
    collection(name) {
      assert.equal(name, 'users');
      return {
        doc(uid) {
          return {
            async get() {
              calls.push(`profile.get:${uid}`);
              const profile = profiles.get(uid);
              return {
                exists: profile !== undefined,
                data: () => profile,
              };
            },
            async delete() {
              calls.push(`profile.delete:${uid}`);
              if (shouldFailProfileDeletion) {
                throw new Error('Firestore unavailable');
              }
              profiles.delete(uid);
            },
          };
        },
      };
    },
  };
  const auth = {
    async getUser(uid) {
      calls.push(`auth.get:${uid}`);
      if (uid === 'target-uid' && !targetAuthExists) {
        const error = new Error('User not found');
        error.code = 'auth/user-not-found';
        throw error;
      }
      return { uid };
    },
    async deleteUser(uid) {
      calls.push(`auth.delete:${uid}`);
      if (failAuthDeletion) {
        throw new Error('Authentication unavailable');
      }
      targetAuthExists = false;
    },
  };
  const handler = createDeleteUserAccountHandler({
    auth,
    firestore,
    HttpsError: TestHttpsError,
    logger: { error() {}, info() {} },
  });

  return {
    calls,
    handler,
    profiles,
    setProfileDeletionFailure(value) {
      shouldFailProfileDeletion = value;
    },
  };
}

test('requires an authenticated caller', async () => {
  const { handler } = createHarness();
  await assert.rejects(
    handler({ data: { uid: 'target-uid' } }),
    { code: 'unauthenticated' },
  );
});

test('requires the caller user profile to have the admin role', async () => {
  const { handler } = createHarness({ callerRole: 'customer' });
  await assert.rejects(
    handler({
      auth: { uid: 'admin-uid' },
      data: { uid: 'target-uid' },
    }),
    { code: 'permission-denied' },
  );
});

test('protects the caller and all administrator accounts', async () => {
  const harness = createHarness();
  await assert.rejects(
    harness.handler({
      auth: { uid: 'admin-uid' },
      data: { uid: 'admin-uid' },
    }),
    { code: 'failed-precondition' },
  );

  const adminTarget = createHarness({ targetRole: 'admin' });
  await assert.rejects(
    adminTarget.handler({
      auth: { uid: 'admin-uid' },
      data: { uid: 'target-uid' },
    }),
    { code: 'failed-precondition' },
  );
});

test('deletes Authentication before the Firestore profile', async () => {
  const { calls, handler, profiles } = createHarness();
  const result = await handler({
    auth: { uid: 'admin-uid' },
    data: { uid: 'target-uid' },
  });

  assert.deepEqual(result, { success: true });
  assert.equal(profiles.has('target-uid'), false);
  assert.ok(calls.indexOf('auth.delete:target-uid') <
    calls.indexOf('profile.delete:target-uid'));
});

test('does not delete the profile when Authentication deletion fails', async () => {
  const { handler, profiles } = createHarness({ failAuthDeletion: true });
  await assert.rejects(
    handler({
      auth: { uid: 'admin-uid' },
      data: { uid: 'target-uid' },
    }),
    { code: 'internal' },
  );
  assert.equal(profiles.has('target-uid'), true);
});

test('retries profile cleanup if Firestore fails after Auth deletion', async () => {
  const harness = createHarness({ failProfileDeletion: true });
  await assert.rejects(
    harness.handler({
      auth: { uid: 'admin-uid' },
      data: { uid: 'target-uid' },
    }),
    (error) => {
      assert.equal(error.code, 'internal');
      assert.equal(error.details.authAccountDeleted, true);
      assert.match(error.message, /Retry the deletion/);
      return true;
    },
  );

  harness.setProfileDeletionFailure(false);
  const result = await harness.handler({
    auth: { uid: 'admin-uid' },
    data: { uid: 'target-uid' },
  });

  assert.deepEqual(result, { success: true });
  assert.equal(harness.profiles.has('target-uid'), false);
  assert.equal(
    harness.calls.filter((call) => call === 'auth.delete:target-uid').length,
    1,
  );
});

test('cleans the profile when Authentication was already removed', async () => {
  const { calls, handler, profiles } = createHarness({
    authAccountExists: false,
  });
  const result = await handler({
    auth: { uid: 'admin-uid' },
    data: { uid: 'target-uid' },
  });

  assert.deepEqual(result, { success: true });
  assert.equal(profiles.has('target-uid'), false);
  assert.equal(calls.includes('auth.delete:target-uid'), false);
});
