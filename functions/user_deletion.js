function createDeleteUserAccountHandler({
  auth,
  firestore,
  HttpsError,
  logger = console,
}) {
  return async (request) => {
    const callerUid = request.auth?.uid;
    if (!callerUid) {
      throw new HttpsError('unauthenticated', 'Sign in as an administrator.');
    }

    const targetUid = request.data?.uid;
    if (typeof targetUid !== 'string' || targetUid.trim().length === 0) {
      throw new HttpsError('invalid-argument', 'A Firebase UID is required.');
    }

    let callerProfile;
    try {
      callerProfile = await firestore.collection('users').doc(callerUid).get();
    } catch (error) {
      logger.error('Could not verify the administrator profile.', {
        callerUid,
        error,
      });
      throw new HttpsError(
        'internal',
        'Unable to verify administrator permissions.',
      );
    }

    if (targetUid === callerUid) {
      throw new HttpsError(
        'failed-precondition',
        'You cannot delete the currently signed-in administrator account.',
      );
    }

    if (
      !callerProfile.exists ||
      callerProfile.data()?.role?.toString().toLowerCase() !== 'admin'
    ) {
      throw new HttpsError(
        'permission-denied',
        'Only administrators can delete user accounts.',
      );
    }

    let targetProfile;
    try {
      targetProfile = await firestore.collection('users').doc(targetUid).get();
    } catch (error) {
      logger.error('Could not read the target user profile.', {
        callerUid,
        targetUid,
        error,
      });
      throw new HttpsError('internal', 'Unable to verify the target profile.');
    }

    if (
      targetProfile.exists &&
      targetProfile.data()?.role?.toString().toLowerCase() === 'admin'
    ) {
      throw new HttpsError(
        'failed-precondition',
        'Administrator accounts are protected from deletion.',
      );
    }

    let authAccountExists = true;
    try {
      await auth.getUser(targetUid);
    } catch (error) {
      if (error.code === 'auth/user-not-found') {
        authAccountExists = false;
      } else {
        logger.error('Could not verify the target authentication account.', {
          callerUid,
          targetUid,
          error,
        });
        throw new HttpsError(
          'internal',
          'Unable to verify the target Firebase Authentication account.',
        );
      }
    }

    if (!targetProfile.exists) {
      if (!authAccountExists) {
        return { success: true, alreadyDeleted: true };
      }
      throw new HttpsError('not-found', 'The target user profile was not found.');
    }

    if (authAccountExists) {
      try {
        await auth.deleteUser(targetUid);
      } catch (error) {
        if (error.code !== 'auth/user-not-found') {
          logger.error('Failed to delete the target authentication account.', {
            callerUid,
            targetUid,
            error,
          });
          throw new HttpsError(
            'internal',
            'Firebase Authentication deletion failed. The Firestore profile was not deleted.',
          );
        }
      }
    }

    try {
      await firestore.collection('users').doc(targetUid).delete();
    } catch (error) {
      logger.error(
        'Authentication was removed but Firestore profile cleanup failed.',
        { callerUid, targetUid, error },
      );
      throw new HttpsError(
        'internal',
        'The Firebase Authentication account was deleted, but the Firestore profile could not be removed. Retry the deletion to finish cleanup.',
        { authAccountDeleted: true },
      );
    }

    logger.info('Admin deleted a user authentication account and profile.', {
      callerUid,
      targetUid,
    });
    return { success: true };
  };
}

module.exports = { createDeleteUserAccountHandler };
