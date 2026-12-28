const { applicationDefault, initializeApp } = require('firebase-admin/app');
const {
  FieldPath,
  getFirestore,
} = require('firebase-admin/firestore');

const PROJECT_ID = 'skillhub-ba20a';
const PAGE_SIZE = 450;
const APPROVED_STATUSES = new Set(['approved', 'confirmed', 'completed']);

function normalizeWhatsappNumber(value) {
  let compact = String(value || '').replace(/[\s().\-\[\]]/g, '');
  if (!/^\+?\d+$/.test(compact)) return null;

  if (compact.startsWith('00')) {
    compact = `+${compact.slice(2)}`;
  } else if (compact.startsWith('03') && compact.length === 11) {
    compact = `+92${compact.slice(1)}`;
  } else if (!compact.startsWith('+')) {
    compact = `+${compact}`;
  }

  const digits = compact.slice(1);
  if (digits.length < 8 || digits.length > 15 || digits.startsWith('0')) {
    return null;
  }
  return `+${digits}`;
}

function maskWhatsappNumber(value) {
  const digits = String(value || '').replace(/\D/g, '');
  if (!digits) return value ? '[invalid number]' : '[missing]';
  return `${'*'.repeat(Math.max(4, digits.length - 4))}${digits.slice(-4)}`;
}

function getOwnerReplacement(ownerUid, owner, hallNumbersByOwner) {
  if (!ownerUid || !owner || !owner.exists) return null;
  const profileNumber = normalizeWhatsappNumber(owner.data.ownerWhatsapp);
  if (profileNumber) return profileNumber;

  const legacyNumbers = hallNumbersByOwner.get(ownerUid) || new Set();
  if (legacyNumbers.size !== 1) return null;
  return legacyNumbers.values().next().value;
}

function buildHallPlans({ halls, owners, bookings, contacts }) {
  const hallNumbersByOwner = new Map();
  for (const hall of halls) {
    const ownerUid = String(hall.data.ownerId || '').trim();
    const number = normalizeWhatsappNumber(hall.data.ownerWhatsapp);
    if (!ownerUid || !number) continue;
    if (!hallNumbersByOwner.has(ownerUid)) {
      hallNumbersByOwner.set(ownerUid, new Set());
    }
    hallNumbersByOwner.get(ownerUid).add(number);
  }

  const bookingsByHall = new Map();
  for (const booking of bookings) {
    const hallId = String(booking.data.hallId || '').trim();
    if (!hallId) continue;
    if (!bookingsByHall.has(hallId)) bookingsByHall.set(hallId, []);
    bookingsByHall.get(hallId).push(booking);
  }

  return halls.map((hall) => {
    const ownerUid = String(hall.data.ownerId || '').trim();
    const owner = owners.get(ownerUid);
    const ownerNumber = owner && owner.exists
      ? normalizeWhatsappNumber(owner.data.ownerWhatsapp)
      : null;
    const legacyNumber = normalizeWhatsappNumber(hall.data.ownerWhatsapp);
    const ownerCandidates = hallNumbersByOwner.get(ownerUid) || new Set();
    const replacementNumber = getOwnerReplacement(
      ownerUid,
      owner,
      hallNumbersByOwner,
    );
    const approvedBookings = (bookingsByHall.get(hall.id) || [])
      .filter((booking) => APPROVED_STATUSES.has(
        String(booking.data.status || '').toLowerCase(),
      ));
    const relatedBookings = approvedBookings.filter(
      (booking) => booking.data.ownerId === ownerUid,
    );
    const mismatchedBookings = approvedBookings.length - relatedBookings.length;
    const reasons = [];

    if (!ownerUid) reasons.push('Hall has no owner UID.');
    else if (!owner || !owner.exists) {
      reasons.push('Owner profile is missing; legacy contact will be preserved.');
    } else if (ownerNumber) {
      if (legacyNumber && legacyNumber !== ownerNumber) {
        reasons.push(
          'Valid hall and profile numbers differ; legacy hall number will be preserved for review.',
        );
      }
    } else if (ownerCandidates.size > 1) {
      reasons.push(
        'Owner has conflicting valid legacy hall numbers; no profile number will be selected.',
      );
    } else if (!replacementNumber) {
      const rawLegacy = hall.data.ownerWhatsapp;
      reasons.push(rawLegacy
        ? 'No valid owner number is available; legacy value will be preserved for manual review.'
        : 'No owner number is available; contact documents cannot be created.');
    }

    if (hall.data.ownerWhatsapp && !legacyNumber) {
      reasons.push('Legacy hall number is invalid and will be preserved for manual review.');
    }
    if (mismatchedBookings > 0) {
      reasons.push(
        `${mismatchedBookings} approved booking(s) reference a different owner.`,
      );
    }

    const bookingPlans = relatedBookings.map((booking) => {
      const contact = contacts.get(booking.id);
      const existingNumber = contact && contact.exists
        ? normalizeWhatsappNumber(contact.data.whatsappNumber)
        : null;
      const preserveExisting = Boolean(existingNumber);
      const contactConflict = Boolean(
        preserveExisting &&
        replacementNumber &&
        existingNumber !== replacementNumber,
      );
      if (contactConflict) {
        reasons.push(
          `Booking ${booking.id} already has a different valid contact; it will be preserved.`,
        );
      }

      return {
        id: booking.id,
        ref: booking.ref,
        existingNumber,
        preserveExisting,
        contactConflict,
        needsWrite: !preserveExisting && Boolean(replacementNumber),
      };
    });

    const ownerUpdateNumber = owner && owner.exists && !ownerNumber &&
      ownerCandidates.size === 1
      ? ownerCandidates.values().next().value
      : null;
    const canCreateBookingContacts = bookingPlans.some(
      (booking) => booking.needsWrite,
    );
    const contactPreview = canCreateBookingContacts
      ? `yes (${bookingPlans.filter((booking) => booking.needsWrite).length} new or repaired document(s))`
      : relatedBookings.length > 0 &&
          bookingPlans.every((booking) => booking.preserveExisting) &&
          bookingPlans.every((booking) =>
            !replacementNumber || booking.existingNumber === replacementNumber
          )
        ? 'no (already migrated; valid contacts will be preserved)'
        : relatedBookings.length > 0 &&
            bookingPlans.some((booking) => booking.preserveExisting)
          ? 'no (existing valid contact(s) will be preserved; review conflicts)'
        : 'no';
    const allContactsMatchReplacement = Boolean(replacementNumber) &&
      bookingPlans.every((booking) =>
        booking.existingNumber === replacementNumber ||
        booking.needsWrite
      );
    const canClearLegacy = Boolean(
      hall.data.ownerWhatsapp &&
      legacyNumber &&
      replacementNumber &&
      legacyNumber === replacementNumber &&
      (ownerNumber === replacementNumber || ownerUpdateNumber === replacementNumber) &&
      allContactsMatchReplacement,
    );

    if (relatedBookings.length === 0) {
      reasons.push('No approved bookings for this hall need a contact document.');
    }
    if (
      hall.data.ownerWhatsapp &&
      legacyNumber &&
      replacementNumber &&
      legacyNumber === replacementNumber &&
      !allContactsMatchReplacement
    ) {
      reasons.push(
        'Not all approved booking contacts match the replacement; legacy number will be preserved.',
      );
    }

    return {
      hallId: hall.id,
      hallRef: hall.ref,
      ownerUid: ownerUid || '[missing]',
      owner,
      ownerNumber,
      ownerUpdateNumber,
      legacyRaw: hall.data.ownerWhatsapp,
      legacyNumber,
      replacementNumber,
      bookingPlans,
      canCreateBookingContacts,
      contactPreview,
      canClearLegacy,
      reasons: [...new Set(reasons)],
    };
  });
}

function formatPreview(plans) {
  const rows = plans.map((plan) => [
    `Hall ID: ${plan.hallId}`,
    `Owner UID: ${plan.ownerUid}`,
    `Existing WhatsApp: ${maskWhatsappNumber(plan.legacyRaw)}`,
    `Normalized number: ${plan.replacementNumber || '[none]'}`,
    `Booking contact can be created: ${plan.contactPreview}`,
    `Reason: ${plan.reasons.length ? plan.reasons.join(' ') : 'Ready.'}`,
  ].join('\n'));

  return [
    `Owner contact migration preview (${plans.length} hall(s))`,
    ...rows,
  ].join('\n\n');
}

function parseArguments(args) {
  const confirmationPrefix = '--confirm-project=';
  let dryRunRequested = false;
  let applyRequested = false;
  let confirmation = '';

  for (const argument of args) {
    if (argument === '--apply') {
      applyRequested = true;
    } else if (argument === '--dry-run') {
      dryRunRequested = true;
    } else if (argument.startsWith(confirmationPrefix)) {
      confirmation = argument.slice(confirmationPrefix.length);
    } else {
      throw new Error(`Unknown migration argument: ${argument}`);
    }
  }

  if (dryRunRequested && applyRequested) {
    throw new Error('Choose either --dry-run or --apply, not both.');
  }
  const mode = applyRequested ? 'apply' : 'dry-run';
  if (mode === 'apply' && confirmation !== PROJECT_ID) {
    throw new Error(
      `Writes require --confirm-project=${PROJECT_ID}. No writes were performed.`,
    );
  }
  if (mode === 'dry-run' && confirmation) {
    throw new Error('The project confirmation is only valid with --apply.');
  }
  return { mode };
}

async function loadAllDocuments(collection, documentIdField) {
  const documents = [];
  let cursor;

  while (true) {
    let query = collection.orderBy(documentIdField).limit(PAGE_SIZE);
    if (cursor) query = query.startAfter(cursor);
    const snapshot = await query.get();
    if (snapshot.empty) break;

    documents.push(...snapshot.docs);
    cursor = snapshot.docs[snapshot.docs.length - 1];
    if (snapshot.size < PAGE_SIZE) break;
  }
  return documents;
}

async function loadMigrationPlans(db) {
  const hallDocs = await loadAllDocuments(
    db.collection('halls'),
    FieldPath.documentId(),
  );
  const bookingDocs = await loadAllDocuments(
    db.collection('bookings'),
    FieldPath.documentId(),
  );
  const ownerUids = [...new Set(
    hallDocs.map((hall) => String(hall.data().ownerId || '').trim())
      .filter(Boolean),
  )];
  const owners = new Map();
  for (const ownerUid of ownerUids) {
    const snapshot = await db.collection('users').doc(ownerUid).get();
    owners.set(ownerUid, {
      exists: snapshot.exists,
      data: snapshot.data() || {},
      ref: snapshot.ref,
    });
  }

  const bookings = bookingDocs.map((booking) => ({
    id: booking.id,
    data: booking.data(),
    ref: booking.ref,
  }));
  const eligibleBookings = bookings.filter((booking) =>
    APPROVED_STATUSES.has(String(booking.data.status || '').toLowerCase()),
  );
  const contacts = new Map();
  for (const booking of eligibleBookings) {
    const snapshot = await booking.ref
      .collection('owner_contact')
      .doc('whatsapp')
      .get();
    contacts.set(booking.id, {
      exists: snapshot.exists,
      data: snapshot.data() || {},
      ref: snapshot.ref,
    });
  }

  return buildHallPlans({
    halls: hallDocs.map((hall) => ({
      id: hall.id,
      data: hall.data(),
      ref: hall.ref,
    })),
    owners,
    bookings,
    contacts,
  });
}

async function applyPlans(plans) {
  const verifiedOwnerNumbers = new Map();

  for (const plan of plans) {
    if (!plan.ownerUid || !plan.owner || !plan.owner.exists) continue;
    const targetNumber = plan.replacementNumber;
    if (!targetNumber) continue;

    if (!verifiedOwnerNumbers.has(plan.ownerUid)) {
      const ownerRef = plan.owner.ref;
      const current = await ownerRef.get();
      const currentNumber = normalizeWhatsappNumber(
        current.data()?.ownerWhatsapp,
      );
      if (currentNumber && currentNumber !== targetNumber) {
        throw new Error(
          `Owner ${plan.ownerUid} contact changed after preview; rerun the preview.`,
        );
      }
      if (!currentNumber) {
        if (!plan.ownerUpdateNumber) continue;
        await ownerRef.update({ ownerWhatsapp: plan.ownerUpdateNumber });
      }

      const verified = await ownerRef.get();
      const verifiedNumber = normalizeWhatsappNumber(
        verified.data()?.ownerWhatsapp,
      );
      if (verifiedNumber !== targetNumber) {
        throw new Error(
          `Could not verify owner ${plan.ownerUid} contact; legacy fields were not cleared.`,
        );
      }
      verifiedOwnerNumbers.set(plan.ownerUid, verifiedNumber);
    }
  }

  for (const plan of plans) {
    const targetNumber = verifiedOwnerNumbers.get(plan.ownerUid);
    for (const booking of plan.bookingPlans) {
      const contactRef = booking.ref
        .collection('owner_contact')
        .doc('whatsapp');
      const current = await contactRef.get();
      const currentNumber = current.exists
        ? normalizeWhatsappNumber(current.data()?.whatsappNumber)
        : null;

      if (currentNumber) continue;
      if (!targetNumber) continue;

      await contactRef.set({ whatsappNumber: targetNumber }, { merge: true });
      const verified = await contactRef.get();
      if (
        normalizeWhatsappNumber(verified.data()?.whatsappNumber) !== targetNumber
      ) {
        throw new Error(
          `Could not verify booking ${booking.id} contact; its hall number was not cleared.`,
        );
      }
    }
  }

  for (const plan of plans) {
    if (!plan.canClearLegacy) continue;
    const targetNumber = verifiedOwnerNumbers.get(plan.ownerUid);
    if (!targetNumber || targetNumber !== plan.legacyNumber) continue;

    const owner = await plan.owner.ref.get();
    if (
      normalizeWhatsappNumber(owner.data()?.ownerWhatsapp) !== targetNumber
    ) {
      continue;
    }

    let contactsVerified = true;
    for (const booking of plan.bookingPlans) {
      const contact = await booking.ref
        .collection('owner_contact')
        .doc('whatsapp')
        .get();
      if (
        !contact.exists ||
        normalizeWhatsappNumber(contact.data()?.whatsappNumber) !== targetNumber
      ) {
        contactsVerified = false;
        break;
      }
    }
    if (!contactsVerified) continue;

    const hall = await plan.hallRef.get();
    if (normalizeWhatsappNumber(hall.data()?.ownerWhatsapp) !== targetNumber) {
      continue;
    }
    await plan.hallRef.update({ ownerWhatsapp: '' });
    const verifiedHall = await plan.hallRef.get();
    if (verifiedHall.data()?.ownerWhatsapp !== '') {
      throw new Error(
        `Could not verify clearing the legacy number on hall ${plan.hallId}.`,
      );
    }
  }
}

async function main(args = process.argv.slice(2)) {
  const { mode } = parseArguments(args);
  const app = initializeApp({
    credential: applicationDefault(),
    projectId: PROJECT_ID,
  });

  const plans = await loadMigrationPlans(getFirestore(app));
  console.log(formatPreview(plans));
  if (mode === 'dry-run') {
    console.log('\nDry run only. No Firestore writes were performed.');
    return;
  }

  await applyPlans(plans);
  console.log('\nMigration writes completed and verified.');
}

if (require.main === module) {
  main().catch((error) => {
    console.error('Owner-contact migration failed:', error);
    process.exitCode = 1;
  });
}

module.exports = {
  buildHallPlans,
  formatPreview,
  maskWhatsappNumber,
  normalizeWhatsappNumber,
  parseArguments,
};
