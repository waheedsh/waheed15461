const { describe, test } = require('node:test');
const assert = require('node:assert/strict');
const {
  buildHallPlans,
  formatPreview,
  normalizeWhatsappNumber,
  parseArguments,
} = require('./migrate_owner_contacts');

function createPlan({
  hallNumber,
  profileNumber = '',
  ownerExists = true,
  booking = true,
  contactNumber,
  hallId = 'hall-1',
} = {}) {
  const hall = {
    id: hallId,
    data: {
      ownerId: 'owner-1',
      ownerWhatsapp: hallNumber,
    },
  };
  const owner = {
    exists: ownerExists,
    data: { ownerWhatsapp: profileNumber },
  };
  const bookings = booking
    ? [{
        id: 'booking-1',
        data: {
          hallId,
          ownerId: 'owner-1',
          status: 'Approved',
        },
      }]
    : [];
  const contacts = new Map(
    booking && contactNumber
      ? [['booking-1', {
          exists: true,
          data: { whatsappNumber: contactNumber },
        }]]
      : [],
  );

  return buildHallPlans({
    halls: [hall],
    owners: new Map([['owner-1', owner]]),
    bookings,
    contacts,
  })[0];
}

describe('owner contact migration planning', () => {
  test('plans valid legacy number migration and profile verification', () => {
    const plan = createPlan({ hallNumber: '0333 967-4325' });
    const preview = formatPreview([plan]);

    assert.equal(plan.replacementNumber, '+923339674325');
    assert.equal(plan.ownerUpdateNumber, '+923339674325');
    assert.equal(plan.canCreateBookingContacts, true);
    assert.equal(plan.canClearLegacy, true);
    assert.match(preview, /Existing WhatsApp: \*{7}4325/);
    assert.match(preview, /Normalized number: \+923339674325/);
  });

  test('preserves missing contact fields and reports why migration cannot proceed', () => {
    const plan = createPlan({ hallNumber: '' });

    assert.equal(plan.replacementNumber, null);
    assert.equal(plan.canCreateBookingContacts, false);
    assert.equal(plan.canClearLegacy, false);
    assert.match(plan.reasons.join(' '), /No owner number is available/);
  });

  test('preserves invalid legacy numbers for manual review', () => {
    const plan = createPlan({ hallNumber: 'not a phone number' });
    const preview = formatPreview([plan]);

    assert.equal(plan.replacementNumber, null);
    assert.equal(plan.canCreateBookingContacts, false);
    assert.equal(plan.canClearLegacy, false);
    assert.match(plan.reasons.join(' '), /invalid and will be preserved/);
    assert.match(preview, /Existing WhatsApp: \[invalid number\]/);
  });

  test('does not rewrite already-migrated contacts on a subsequent run', () => {
    const plan = createPlan({
      hallNumber: '',
      profileNumber: '+923339674325',
      contactNumber: '+923339674325',
    });

    assert.equal(plan.replacementNumber, '+923339674325');
    assert.equal(plan.canCreateBookingContacts, false);
    assert.match(plan.contactPreview, /already migrated/);
    assert.equal(plan.canClearLegacy, false);
    assert.equal(plan.ownerUpdateNumber, null);
    assert.equal(plan.bookingPlans[0].preserveExisting, true);
  });

  test('never overwrites a different valid booking contact', () => {
    const plan = createPlan({
      hallNumber: '+923339674325',
      profileNumber: '+923339674325',
      contactNumber: '+971501234567',
    });

    assert.equal(plan.bookingPlans[0].preserveExisting, true);
    assert.equal(plan.bookingPlans[0].needsWrite, false);
    assert.equal(plan.canClearLegacy, false);
  });
});

describe('migration command safety', () => {
  test('defaults to dry-run and requires explicit project confirmation for writes', () => {
    assert.deepEqual(parseArguments([]), { mode: 'dry-run' });
    assert.deepEqual(parseArguments(['--dry-run']), { mode: 'dry-run' });
    assert.throws(() => parseArguments(['--apply']), /--confirm-project=skillhub-ba20a/);
    assert.deepEqual(
      parseArguments(['--apply', '--confirm-project=skillhub-ba20a']),
      { mode: 'apply' },
    );
  });

  test('rejects conflicting execution modes', () => {
    assert.throws(() => parseArguments([
      '--dry-run',
      '--apply',
      '--confirm-project=skillhub-ba20a',
    ]), /Choose either --dry-run or --apply/);
  });

  test('normalizes valid international numbers and rejects invalid input', () => {
    assert.equal(normalizeWhatsappNumber('+971 50 123 4567'), '+971501234567');
    assert.equal(normalizeWhatsappNumber('bad-number'), null);
  });
});
