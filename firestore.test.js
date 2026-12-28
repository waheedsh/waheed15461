
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");

const {
  doc,
  collection,
  getDoc,
  getDocs,
  query,
  orderBy,
  where,
  setDoc,
  updateDoc,
  deleteDoc,
  addDoc,
  runTransaction,
  serverTimestamp,
  Timestamp,
  writeBatch,
} = require("firebase/firestore");

const fs = require("fs");
const path = require("path");

let testEnv;

beforeAll(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: "skillhub-ba20a",
    firestore: {
      host: "127.0.0.1",
      port: 8080,
      rules: fs.readFileSync(
        path.join(__dirname, "firestore.rules"),
        "utf8"
      ),
    },
  });
}, 30000);

afterEach(async () => {
  if (testEnv) {
    await testEnv.clearFirestore();
  }
});

afterAll(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

function makeChatRoomData({
  bookingId = "booking1",
  customerId = "customer1",
  customerName = "Customer One",
  ownerId = "owner1",
  hallId = "hall1",
  hallName = "Hall One",
  timestamp = Timestamp.fromDate(new Date("2026-01-01T00:00:00Z")),
} = {}) {
  return {
    bookingId,
    hallId,
    hallName,
    customerId,
    customerName,
    ownerId,
    ownerName: "Hall Owner",
    participants: [customerId, ownerId],
    lastMessage: "",
    lastMessageId: "",
    lastMessageAt: timestamp,
    unreadCountCustomer: 0,
    unreadCountOwner: 0,
    lastReadAtCustomer: timestamp,
    lastReadAtOwner: timestamp,
    createdAt: timestamp,
    updatedAt: timestamp,
  };
}

function makeCommissionData({
  bookingId = "booking1",
  paymentId = "payment1",
  totalPrice = 51000,
  commissionAmountPaise,
  ownerSharePaise,
  createdAt = serverTimestamp(),
} = {}) {
  const totalBookingAmountPaise = totalPrice * 100;
  const commissionPaise =
    commissionAmountPaise ?? Math.floor((totalBookingAmountPaise * 3 + 50) / 100);
  return {
    bookingId,
    hallId: "hall1",
    ownerId: "owner1",
    ownerName: "Owner One",
    customerId: "customer1",
    customerName: "Customer One",
    hallName: "Hall One",
    totalBookingAmountPaise,
    commissionRate: 3,
    commissionAmountPaise: commissionPaise,
    ownerSharePaise: ownerSharePaise ??
      totalBookingAmountPaise - commissionPaise,
    customerPaymentStatus: "success",
    status: "pending",
    commissionStatus: "pending",
    paymentId,
    receivedAmountPaise: 0,
    pendingSettlementId: "",
    pendingAmountPaise: 0,
    createdAt,
    updatedAt: createdAt,
  };
}

function makeOwnerPaymentMethodsData(version, ownerId = "owner1") {
  const method = ({
    enabled = false,
    accountHolder = "",
    accountNumber = "",
    bankName = "",
  } = {}) => ({
    enabled,
    accountHolder,
    accountNumber,
    bankName,
    branchName: "",
    instructions: "",
  });

  return {
    easypaisa: method({
      enabled: true,
      accountHolder: "Owner One",
      accountNumber: "03001234567",
    }),
    jazzcash: method(),
    bank_transfer: method(),
    version,
    updatedAt: serverTimestamp(),
    updatedBy: ownerId,
  };
}

function makeHallProfile(overrides = {}) {
  return {
    category: "Wedding & Event Hall",
    province: "Khyber Pakhtunkhwa",
    country: "Pakistan",
    area: "Pakha Ghulam",
    landmark: "Kabootar Chowk",
    road: "Peshawar Ring Road",
    plusCode: "2JJ5+MF6",
    phoneNumbers: [],
    whatsappNumber: "",
    email: "",
    facebookUrl: "",
    tiktokUrl: "",
    venueListingUrl: "",
    publicLinksVerified: false,
    services: ["Barat Ceremony"],
    serviceCatalog: [],
    servicesVerified: false,
    verificationSections: {},
    cancellationPolicy: "",
    pricing: {
      perHeadCatering: null,
      hallRental: null,
      decoration: null,
      serviceCharges: null,
      taxCharges: null,
      advanceBooking: null,
      totalPackage: null,
      packages: [],
    },
    minimumCapacity: null,
    maximumCapacity: null,
    numberOfHalls: null,
    indoorOutdoor: "",
    parkingAvailable: null,
    parkingCapacity: null,
    airConditioning: null,
    stageAvailable: null,
    stageAvailabilityNote: "",
    cateringAvailable: null,
    cateringAvailabilityNote: "",
    decorationAvailable: null,
    eventTypes: [],
    openingHours: "",
    gallery: [],
    contactVerified: false,
    venueDetailsVerified: false,
    ...overrides,
  };
}

async function seedVerifiedCommission() {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      name: "Owner One",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
      name: "Customer One",
    });
    await setDoc(doc(db, "users/customer2"), {
      uid: "customer2",
      role: "customer",
      name: "Customer Two",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
      name: "Owner Two",
    });
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
      name: "Admin One",
    });
    await setDoc(doc(db, "halls/hall1"), { ownerId: "owner1" });
    await setDoc(doc(db, "bookings/booking1"), {
      bookingId: "booking1",
      userId: "customer1",
      customerName: "Customer One",
      ownerId: "owner1",
      hallId: "hall1",
      hallName: "Hall One",
      status: "Confirmed",
      paymentStatus: "Paid",
      paymentId: "payment1",
      totalPrice: 51000,
    });
    await setDoc(doc(db, "payments/payment1"), {
      bookingId: "booking1",
      customerId: "customer1",
      ownerId: "owner1",
      totalAmount: 51000,
      paymentMethod: "Easypaisa",
      paymentMode: "owner_manual_easypaisa",
      paymentStatus: "success",
      reviewedBy: "owner1",
    });
    await setDoc(doc(db, "commissions/booking1"), makeCommissionData());
    await setDoc(doc(db, "system_config/payment_methods"), {
      easypaisa: {
        enabled: true,
        accountHolder: "Platform Admin",
        accountNumber: "03000000000",
      },
      jazzcash: {
        enabled: true,
        accountHolder: "Platform Admin",
        accountNumber: "03000000001",
      },
      bank_transfer: {
        enabled: true,
        accountHolder: "Platform Admin",
        accountNumber: "000012345678",
        bankName: "Test Bank",
      },
    });
  });
}

async function seedAwaitingOwnerPayment() {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      name: "Owner One",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
      name: "Owner Two",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
      name: "Customer One",
    });
    await setDoc(doc(db, "halls/hall1"), { ownerId: "owner1" });
    await setDoc(doc(db, "bookings/booking1"), {
      bookingId: "booking1",
      userId: "customer1",
      customerName: "Customer One",
      ownerId: "owner1",
      hallId: "hall1",
      hallName: "Hall One",
      status: "Approved",
      paymentStatus: "Verification Pending",
      paymentId: "payment1",
      totalPrice: 51000,
    });
    await setDoc(doc(db, "payments/payment1"), {
      bookingId: "booking1",
      customerId: "customer1",
      ownerId: "owner1",
      totalAmount: 51000,
      paymentMethod: "Easypaisa",
      paymentMode: "owner_manual_easypaisa",
      paymentStatus: "pending_verification",
      customerName: "Customer One",
      hallId: "hall1",
      hallName: "Hall One",
      transactionReference: "CUSTOMER-TXN-1",
      senderNumber: "03001234567",
      createdAt: Timestamp.now(),
      submittedAt: Timestamp.now(),
    });
  });
}

async function approveOwnerPayment(ownerDb, commissionData = makeCommissionData()) {
  await runTransaction(ownerDb, async (transaction) => {
    const paymentRef = doc(ownerDb, "payments/payment1");
    const bookingRef = doc(ownerDb, "bookings/booking1");
    const commissionRef = doc(ownerDb, "commissions/booking1");
    const userRef = doc(ownerDb, "users/owner1");
    await transaction.get(paymentRef);
    await transaction.get(bookingRef);
    await transaction.get(commissionRef);
    await transaction.get(userRef);

    transaction.update(paymentRef, {
      paymentStatus: "success",
      reviewedBy: "owner1",
      reviewedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
    transaction.update(bookingRef, {
      status: "Confirmed",
      paymentStatus: "Paid",
      updatedAt: serverTimestamp(),
    });
    transaction.set(commissionRef, commissionData);
  });
}

async function seedChatFixtures({ includeRoom = true } = {}) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
      name: "Customer One",
    });
    await setDoc(doc(db, "users/customer2"), {
      uid: "customer2",
      role: "customer",
      name: "Customer Two",
    });
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      name: "Owner One",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
      name: "Owner Two",
    });
    await setDoc(doc(db, "halls/hall1"), { ownerId: "owner1" });
    await setDoc(doc(db, "halls/hall2"), { ownerId: "owner2" });
    await setDoc(doc(db, "bookings/booking1"), {
      bookingId: "booking1",
      userId: "customer1",
      customerName: "Customer One",
      ownerId: "owner1",
      hallId: "hall1",
      hallName: "Hall One",
      status: "Pending",
    });
    await setDoc(doc(db, "bookings/booking2"), {
      bookingId: "booking2",
      userId: "customer2",
      customerName: "Customer Two",
      ownerId: "owner2",
      hallId: "hall2",
      hallName: "Hall Two",
      status: "Approved",
    });
    if (includeRoom) {
      await setDoc(
        doc(db, "chats/booking1"),
        makeChatRoomData()
      );
      await setDoc(
        doc(db, "chats/booking2"),
        makeChatRoomData({
          bookingId: "booking2",
          customerId: "customer2",
          customerName: "Customer Two",
          ownerId: "owner2",
          hallId: "hall2",
          hallName: "Hall Two",
        })
      );
      await setDoc(
        doc(db, "chats/booking1/messages/seed-message"),
        {
          senderId: "customer1",
          senderName: "Customer One",
          recipientId: "owner1",
          text: "Hello",
          createdAt: Timestamp.fromDate(
            new Date("2026-01-01T00:01:00Z")
          ),
        }
      );
    }
  });
}

test("Customer cannot change their role to admin", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "users/customer1"), {
      uid: "customer1",
      role: "customer",
      name: "Test Customer",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();

  await assertFails(
    updateDoc(doc(db, "users/customer1"), {
      role: "admin",
    })
  );
});

test("Customer cannot read another customer's booking", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "bookings/booking1"), {
      userId: "customer1",
      status: "Pending",
      paymentStatus: "Unpaid",
    });
  });

  const db = testEnv.authenticatedContext("customer2").firestore();

  await assertFails(
    getDoc(doc(db, "bookings/booking1"))
  );
});

test("Customer can read their own user profile", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "users/customer1"), {
      uid: "customer1",
      role: "customer",
      name: "Test Customer",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();

  await assertSucceeds(
    getDoc(doc(db, "users/customer1"))
  );
});

test("Users can read and manage only their own favorites", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "halls/hall1"), {
      ownerId: "owner1",
      isDeleted: false,
    });
    await setDoc(
      doc(context.firestore(), "users/customer1/favorites/hall1"),
      {
        hallId: "hall1",
        hallName: "Test Hall",
        imageUrl: "",
        location: "Test Location",
        city: "Test City",
        price: 51000,
        capacity: 200,
        rating: 4.5,
        createdAt: serverTimestamp(),
      }
    );
  });

  const ownerDb = testEnv.authenticatedContext("customer1").firestore();
  const otherDb = testEnv.authenticatedContext("customer2").firestore();

  await assertSucceeds(
    getDocs(collection(ownerDb, "users/customer1/favorites"))
  );
  await assertSucceeds(
    deleteDoc(doc(ownerDb, "users/customer1/favorites/hall1"))
  );
  await assertFails(
    getDocs(collection(otherDb, "users/customer1/favorites"))
  );
  await assertFails(
    setDoc(doc(otherDb, "users/customer1/favorites/hall1"), {
      hallId: "hall1",
      hallName: "Test Hall",
      imageUrl: "",
      location: "Test Location",
      city: "Test City",
      price: 51000,
      capacity: 200,
      rating: 4.5,
      createdAt: serverTimestamp(),
    })
  );
});

test("Favorite writes must match the hall document and allowed fields", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "halls/hall1"), {
      ownerId: "owner1",
      isDeleted: false,
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();
  const favorite = {
    hallId: "hall1",
    hallName: "Test Hall",
    imageUrl: "",
    location: "Test Location",
    city: "Test City",
    price: 51000,
    capacity: 200,
    rating: 4.5,
    createdAt: serverTimestamp(),
  };

  await assertSucceeds(
    setDoc(doc(db, "users/customer1/favorites/hall1"), favorite)
  );
  await assertFails(
    setDoc(doc(db, "users/customer1/favorites/other-hall"), favorite)
  );
  await assertFails(
    setDoc(doc(db, "users/customer1/favorites/hall1"), {
      ...favorite,
      adminOnlyData: true,
    })
  );
});

test("Customer cannot read another user's private owner profile", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      ownerWhatsapp: "+923001234567",
      email: "owner@example.test",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();
  await assertFails(getDoc(doc(db, "users/owner1")));
});

test("Only customers with their own approved booking can read its WhatsApp contact", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(db, "users/customer2"), {
      uid: "customer2",
      role: "customer",
    });
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      ownerWhatsapp: "+923001234567",
      bankAccount: "private-account",
    });
    await setDoc(doc(db, "halls/hall1"), {
      ownerId: "owner1",
      ownerWhatsapp: "+923001234567",
      isActive: true,
    });
    await setDoc(doc(db, "halls/hall2"), {
      ownerId: "owner2",
      ownerWhatsapp: "",
      isActive: true,
    });
    await setDoc(doc(db, "bookings/approved-booking"), {
      userId: "customer1",
      ownerId: "owner1",
      hallId: "hall1",
      status: "Approved",
    });
    await setDoc(doc(db, "bookings/pending-booking"), {
      userId: "customer1",
      ownerId: "owner1",
      hallId: "hall1",
      status: "Pending",
    });
    await setDoc(
      doc(db, "bookings/approved-booking/owner_contact/whatsapp"),
      { whatsappNumber: "+923001234567" }
    );
    await setDoc(
      doc(db, "bookings/pending-booking/owner_contact/whatsapp"),
      { whatsappNumber: "+923001234567" }
    );
  });

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const otherCustomerDb = testEnv.authenticatedContext("customer2").firestore();
  const contactPath = "bookings/approved-booking/owner_contact/whatsapp";

  await assertSucceeds(getDoc(doc(customerDb, contactPath)));
  await assertFails(getDoc(doc(otherCustomerDb, contactPath)));
  await assertFails(
    getDoc(doc(customerDb, "bookings/pending-booking/owner_contact/whatsapp"))
  );
  await assertFails(getDocs(collection(customerDb, "bookings/approved-booking/owner_contact")));
  await assertFails(getDoc(doc(customerDb, "users/owner1")));
  await assertFails(getDoc(doc(customerDb, "halls/hall1")));
  const publicHalls = await assertSucceeds(
    getDocs(
      query(
        collection(customerDb, "halls"),
        where("isActive", "==", true),
        where("ownerWhatsapp", "==", "")
      )
    )
  );
  expect(publicHalls.docs.map((hall) => hall.id)).toEqual(["hall2"]);
  await assertFails(
    setDoc(doc(customerDb, contactPath), {
      whatsappNumber: "+923009999999",
    })
  );
});

test("Hall-owner contact writes must match the private owner payment contact", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      ownerWhatsapp: "+923001234567",
    });
    await setDoc(doc(db, "halls/hall1"), {
      ownerId: "owner1",
      ownerWhatsapp: "",
    });
    await setDoc(doc(db, "bookings/booking1"), {
      userId: "customer1",
      ownerId: "owner1",
      hallId: "hall1",
      status: "Approved",
    });
  });

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const contact = doc(ownerDb, "bookings/booking1/owner_contact/whatsapp");

  await assertSucceeds(
    setDoc(contact, { whatsappNumber: "+923001234567" })
  );
  await assertFails(
    setDoc(contact, { whatsappNumber: "+923009999999" })
  );
});

test("Owner WhatsApp save flow creates and updates only the owner's contact", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      role: "hallOwner",
      ownerWhatsapp: "",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
      ownerWhatsapp: "",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
      ownerWhatsapp: "",
    });
    await setDoc(doc(db, "halls/hall1"), {
      ownerId: "owner1",
      ownerWhatsapp: "+923000000000",
    });
    await setDoc(doc(db, "bookings/booking1"), {
      userId: "customer1",
      ownerId: "owner1",
      hallId: "hall1",
      status: "Approved",
    });
  });

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const ownerProfile = doc(ownerDb, "users/owner1");
  const ownerHall = doc(ownerDb, "halls/hall1");
  const bookingContact = doc(
    ownerDb,
    "bookings/booking1/owner_contact/whatsapp"
  );
  await assertSucceeds(
    updateDoc(ownerProfile, {
      ownerWhatsapp: "+923001234567",
      updatedAt: serverTimestamp(),
    })
  );
  await assertSucceeds(
    updateDoc(ownerHall, {
      ownerWhatsapp: "",
      updatedAt: serverTimestamp(),
    })
  );
  await assertSucceeds(
    setDoc(bookingContact, { whatsappNumber: "+923001234567" })
  );
  await assertSucceeds(
    updateDoc(ownerProfile, {
      ownerWhatsapp: "+923009999999",
      updatedAt: serverTimestamp(),
    })
  );
  await assertSucceeds(
    setDoc(bookingContact, { whatsappNumber: "+923009999999" })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "users/owner2"), {
      ownerWhatsapp: "+923001234567",
      updatedAt: serverTimestamp(),
    })
  );
  await assertFails(
    setDoc(
      doc(
        testEnv.authenticatedContext("owner2").firestore(),
        "bookings/booking1/owner_contact/whatsapp"
      ),
      { whatsappNumber: "+923001234567" }
    )
  );
  await assertFails(
    updateDoc(doc(ownerDb, "users/owner1"), {
      ownerWhatsapp: "+923001234567",
      role: "admin",
      updatedAt: serverTimestamp(),
    })
  );

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  await assertFails(
    updateDoc(doc(customerDb, "users/customer1"), {
      ownerWhatsapp: "+923001234567",
      updatedAt: serverTimestamp(),
    })
  );
});

test("Owner contact synchronization succeeds when split below Rules access-call limit", async () => {
  const bookingCount = 13;
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
      ownerWhatsapp: "+923001234567",
    });
    for (let index = 0; index < bookingCount; index += 1) {
      const suffix = String(index);
      await setDoc(doc(db, `halls/hall${suffix}`), {
        ownerId: "owner1",
      });
      await setDoc(doc(db, `bookings/booking${suffix}`), {
        userId: "customer1",
        ownerId: "owner1",
        hallId: `hall${suffix}`,
        status: "Approved",
      });
    }
  });

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const allWrites = writeBatch(ownerDb);
  for (let index = 0; index < bookingCount; index += 1) {
    allWrites.set(
      doc(ownerDb, `bookings/booking${index}/owner_contact/whatsapp`),
      { whatsappNumber: "+923001234567" }
    );
  }
  await assertFails(allWrites.commit());

  for (let start = 0; start < bookingCount; start += 4) {
    const batch = writeBatch(ownerDb);
    const end = Math.min(start + 4, bookingCount);
    for (let index = start; index < end; index += 1) {
      batch.set(
        doc(ownerDb, `bookings/booking${index}/owner_contact/whatsapp`),
        { whatsappNumber: "+923001234567" }
      );
    }
    await assertSucceeds(batch.commit());
  }
});

test("Owner payment-method retries replace legacy fields without widening access", async () => {
  const timestamp = Timestamp.fromDate(new Date("2026-01-01T00:00:00Z"));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    await setDoc(doc(db, "users/owner3"), {
      uid: "owner3",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    const legacySettings = makeOwnerPaymentMethodsData(1);
    delete legacySettings.version;
    await setDoc(doc(db, "owner_payment_methods/owner1"), {
      ...legacySettings,
      updatedAt: timestamp,
      legacyMetadata: "created-by-previous-client",
    });
    await setDoc(doc(db, "owner_payment_methods/owner2"), {
      ...makeOwnerPaymentMethodsData(1, "owner2"),
      version: null,
      updatedAt: timestamp,
      bankTransfer: null,
    });
  });

  const owner1Db = testEnv.authenticatedContext("owner1").firestore();
  const ownSettings = doc(owner1Db, "owner_payment_methods/owner1");
  await assertSucceeds(
    runTransaction(owner1Db, async (transaction) => {
      const existing = await transaction.get(ownSettings);
      const currentVersion =
        Number.isInteger(existing.data().version)
          ? existing.data().version
          : 0;
      transaction.set(
        ownSettings,
        makeOwnerPaymentMethodsData(currentVersion + 1)
      );
    })
  );
  const updatedSettings = await getDoc(ownSettings);
  expect(updatedSettings.data().version).toBe(1);
  expect(updatedSettings.data().legacyMetadata).toBeUndefined();
  await assertSucceeds(
    runTransaction(owner1Db, async (transaction) => {
      const existing = await transaction.get(ownSettings);
      transaction.set(
        ownSettings,
        makeOwnerPaymentMethodsData(existing.data().version + 1)
      );
    })
  );
  expect((await getDoc(ownSettings)).data().version).toBe(2);
  await assertFails(
    runTransaction(owner1Db, async (transaction) => {
      const existing = await transaction.get(ownSettings);
      const invalid = makeOwnerPaymentMethodsData(existing.data().version + 1);
      invalid.easypaisa.enabled = "true";
      transaction.set(ownSettings, invalid);
    })
  );
  await assertFails(
    runTransaction(owner1Db, async (transaction) => {
      const existing = await transaction.get(ownSettings);
      const invalid = makeOwnerPaymentMethodsData(existing.data().version + 1);
      invalid.adminAccount = { accountNumber: "not-allowed" };
      transaction.set(ownSettings, invalid);
    })
  );

  const owner2Db = testEnv.authenticatedContext("owner2").firestore();
  const owner2Settings = doc(owner2Db, "owner_payment_methods/owner2");
  await assertSucceeds(
    runTransaction(owner2Db, async (transaction) => {
      const existing = await transaction.get(owner2Settings);
      const currentVersion =
        Number.isInteger(existing.data().version)
          ? existing.data().version
          : 0;
      transaction.set(
        owner2Settings,
        makeOwnerPaymentMethodsData(currentVersion + 1, "owner2")
      );
    })
  );
  expect((await getDoc(owner2Settings)).data().version).toBe(1);

  const owner3Db = testEnv.authenticatedContext("owner3").firestore();
  await assertSucceeds(
    setDoc(
      doc(owner3Db, "owner_payment_methods/owner3"),
      makeOwnerPaymentMethodsData(1, "owner3")
    )
  );
  await assertFails(getDoc(doc(owner2Db, "owner_payment_methods/owner1")));
  await assertFails(
    setDoc(
      doc(owner2Db, "owner_payment_methods/owner1"),
      makeOwnerPaymentMethodsData(3, "owner2")
    )
  );

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  await assertFails(getDoc(doc(customerDb, "owner_payment_methods/owner1")));
  await assertFails(
    setDoc(
      doc(customerDb, "owner_payment_methods/customer1"),
      makeOwnerPaymentMethodsData(1, "customer1")
    )
  );

  const adminDb = testEnv.authenticatedContext("admin1").firestore();
  await assertSucceeds(getDoc(doc(adminDb, "owner_payment_methods/owner1")));
  await assertFails(
    updateDoc(doc(adminDb, "owner_payment_methods/owner1"), {
      version: 3,
    })
  );
});

test("Only a booking customer and its assigned hall owner can read a chat", async () => {
  await seedChatFixtures();

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const otherCustomerDb = testEnv.authenticatedContext("customer2").firestore();
  const otherOwnerDb = testEnv.authenticatedContext("owner2").firestore();

  await assertSucceeds(getDoc(doc(customerDb, "chats/booking1")));
  await assertSucceeds(getDoc(doc(ownerDb, "chats/booking1")));
  await assertFails(getDoc(doc(otherCustomerDb, "chats/booking1")));
  await assertFails(getDoc(doc(otherOwnerDb, "chats/booking1")));
  await assertFails(getDoc(doc(ownerDb, "chats/booking2")));
  await assertSucceeds(
    getDoc(doc(ownerDb, "chats/booking1/messages/seed-message"))
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(ownerDb, "chats/booking1/messages"),
        orderBy("createdAt", "desc")
      )
    )
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(customerDb, "chats/booking1/messages"),
        orderBy("createdAt", "desc")
      )
    )
  );
  await assertFails(
    getDoc(doc(otherCustomerDb, "chats/booking1/messages/seed-message"))
  );
  await assertFails(
    getDocs(
      query(
        collection(otherCustomerDb, "chats/booking1/messages"),
        orderBy("createdAt", "desc")
      )
    )
  );
});

test("Customer inbox queries are scoped to that customer's chats", async () => {
  await seedChatFixtures();
  const customerDb = testEnv.authenticatedContext("customer1").firestore();

  await assertSucceeds(
    getDocs(query(collection(customerDb, "chats"), where("customerId", "==", "customer1")))
  );
  await assertFails(getDocs(collection(customerDb, "chats")));
});

test("Owner inbox queries are scoped to that owner's chats", async () => {
  await seedChatFixtures();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();

  await assertSucceeds(
    getDocs(query(collection(ownerDb, "chats"), where("ownerId", "==", "owner1")))
  );
  await assertFails(
    getDocs(query(collection(ownerDb, "chats"), where("ownerId", "==", "owner2")))
  );
});

test("Only the booking customer can create its matching chat room", async () => {
  await seedChatFixtures({ includeRoom: false });

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();

  await assertSucceeds(
    setDoc(
      doc(customerDb, "chats/booking1"),
      makeChatRoomData({ timestamp: serverTimestamp() })
    )
  );
  await assertSucceeds(getDoc(doc(ownerDb, "chats/booking1")));
  await assertFails(
    setDoc(
      doc(ownerDb, "chats/booking2"),
      makeChatRoomData({
        bookingId: "booking2",
        customerId: "customer2",
        customerName: "Customer Two",
        ownerId: "owner2",
        hallId: "hall2",
        hallName: "Hall Two",
        timestamp: serverTimestamp(),
      })
    )
  );
});

test("Customer can read an absent room for its booking before creating it", async () => {
  await seedChatFixtures({ includeRoom: false });

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const otherCustomerDb = testEnv.authenticatedContext("customer2").firestore();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const bookingRef = doc(customerDb, "bookings/booking1");
  const roomRef = doc(customerDb, "chats/booking1");

  await assertFails(getDoc(doc(otherCustomerDb, "chats/booking1")));
  await assertFails(getDoc(doc(customerDb, "chats/booking2")));
  await assertFails(getDoc(doc(ownerDb, "chats/booking1")));
  await assertSucceeds(
    runTransaction(customerDb, async (transaction) => {
      const booking = await transaction.get(bookingRef);
      const room = await transaction.get(roomRef);
      if (!booking.exists() || room.exists()) {
        throw new Error("Unexpected booking or chat state");
      }
      transaction.set(
        roomRef,
        makeChatRoomData({ timestamp: serverTimestamp() })
      );
    })
  );
  await assertSucceeds(getDoc(doc(ownerDb, "chats/booking1")));
});

test("Chat messages update the correct unread count and are participant-only", async () => {
  await seedChatFixtures();

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const otherCustomerDb = testEnv.authenticatedContext("customer2").firestore();
  const otherOwnerDb = testEnv.authenticatedContext("owner2").firestore();
  const chatRef = doc(customerDb, "chats/booking1");
  const messageRef = doc(collection(customerDb, "chats/booking1/messages"));

  await runTransaction(customerDb, async (transaction) => {
    const room = await transaction.get(chatRef);
    const data = room.data();
    transaction.set(messageRef, {
      senderId: "customer1",
      senderName: "Customer One",
      recipientId: "owner1",
      text: "Can we discuss the booking?",
      createdAt: serverTimestamp(),
    });
    transaction.update(chatRef, {
      lastMessage: "Can we discuss the booking?",
      lastMessageId: messageRef.id,
      lastMessageAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      unreadCountCustomer: data.unreadCountCustomer,
      unreadCountOwner: data.unreadCountOwner + 1,
    });
  });

  await assertSucceeds(getDoc(doc(ownerDb, `chats/booking1/messages/${messageRef.id}`)));
  await assertFails(
    getDoc(doc(otherCustomerDb, `chats/booking1/messages/${messageRef.id}`))
  );
  await assertFails(
    getDoc(doc(otherOwnerDb, `chats/booking1/messages/${messageRef.id}`))
  );
  await assertSucceeds(
    updateDoc(doc(ownerDb, "chats/booking1"), {
      unreadCountOwner: 0,
      lastReadAtOwner: serverTimestamp(),
    })
  );
  await assertSucceeds(
    updateDoc(chatRef, {
      unreadCountCustomer: 0,
      lastReadAtCustomer: serverTimestamp(),
    })
  );
  await assertFails(
    updateDoc(chatRef, {
      unreadCountOwner: 0,
      lastReadAtOwner: serverTimestamp(),
    })
  );
  await assertFails(
    updateDoc(doc(otherCustomerDb, "chats/booking1"), {
      unreadCountCustomer: 0,
      lastReadAtCustomer: serverTimestamp(),
    })
  );
});

test("Hall owner can send a message only to the linked booking customer", async () => {
  await seedChatFixtures();

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const chatRef = doc(ownerDb, "chats/booking1");
  const messageRef = doc(collection(ownerDb, "chats/booking1/messages"));

  await assertSucceeds(
    runTransaction(ownerDb, async (transaction) => {
      const room = await transaction.get(chatRef);
      const data = room.data();
      transaction.set(messageRef, {
        senderId: "owner1",
        senderName: "Owner One",
        recipientId: "customer1",
        text: "Thanks for contacting us.",
        createdAt: serverTimestamp(),
      });
      transaction.update(chatRef, {
        lastMessage: "Thanks for contacting us.",
        lastMessageId: messageRef.id,
        lastMessageAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
        unreadCountCustomer: data.unreadCountCustomer + 1,
        unreadCountOwner: data.unreadCountOwner,
      });
    })
  );
  await assertSucceeds(
    getDoc(doc(ownerDb, `chats/booking1/messages/${messageRef.id}`))
  );
});

test("Customer payment queries must constrain customerId", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "payments/customer-payment"), {
      bookingId: "booking1",
      customerId: "customer1",
      ownerId: "owner1",
      paymentStatus: "pending_verification",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();
  await assertFails(
    getDocs(query(collection(db, "payments"), where("bookingId", "==", "booking1")))
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(db, "payments"),
        where("bookingId", "==", "booking1"),
        where("customerId", "==", "customer1")
      )
    )
  );
});

test("Customer cannot change their booking payment status", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "bookings/booking2"), {
      userId: "customer1",
      ownerId: "owner1",
      status: "Pending",
      paymentStatus: "Unpaid",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();

  await assertFails(
    updateDoc(doc(db, "bookings/booking2"), {
      paymentStatus: "Paid",
    })
  );
});

test("Customer cannot approve their own booking", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "bookings/booking3"), {
      userId: "customer1",
      ownerId: "owner1",
      status: "Pending",
      paymentStatus: "Unpaid",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();

  await assertFails(
    updateDoc(doc(db, "bookings/booking3"), {
      status: "Approved",
    })
  );
});

test("Only admins can change hall availability or archive a hall", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(db, "halls/hall1"), {
      ownerId: "owner1",
      isActive: true,
      isDeleted: false,
    });
  });

  const adminDb = testEnv.authenticatedContext("admin1").firestore();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const hallForAdmin = doc(adminDb, "halls/hall1");
  const hallForOwner = doc(ownerDb, "halls/hall1");
  const hallForCustomer = doc(customerDb, "halls/hall1");

  await assertFails(updateDoc(hallForOwner, { isActive: false }));
  await assertFails(updateDoc(hallForOwner, { isDeleted: true }));
  await assertFails(deleteDoc(hallForOwner));
  await assertSucceeds(updateDoc(hallForOwner, { name: "Updated Hall" }));
  await assertFails(updateDoc(hallForCustomer, { isActive: false }));
  await assertFails(updateDoc(hallForCustomer, { isDeleted: true }));
  await assertFails(deleteDoc(hallForCustomer));

  await assertSucceeds(updateDoc(hallForAdmin, { isActive: false }));
  await assertSucceeds(updateDoc(hallForAdmin, { isActive: true }));
  await assertSucceeds(
    updateDoc(hallForAdmin, {
      isActive: false,
      isDeleted: true,
    })
  );
  await assertFails(deleteDoc(hallForAdmin));
});

test("Only the authorized hall owner can save a validated venue profile", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    await setDoc(doc(db, "halls/eden"), {
      ownerId: "owner1",
      ownerWhatsapp: "",
      isActive: true,
      isDeleted: false,
      profile: makeHallProfile(),
    });
  });

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const otherOwnerDb = testEnv.authenticatedContext("owner2").firestore();
  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const adminDb = testEnv.authenticatedContext("admin1").firestore();
  const profile = makeHallProfile({
    phoneNumbers: ["03000000000"],
    contactVerified: true,
    servicesVerified: true,
    minimumCapacity: 100,
    maximumCapacity: 300,
    numberOfHalls: 2,
    indoorOutdoor: "Indoor Only",
    parkingAvailable: true,
    parkingCapacity: 150,
    airConditioning: true,
    stageAvailabilityNote: "Available depending on decoration package",
    cateringAvailabilityNote: "Available depending on selected menu",
    openingHours: "10:00 AM – 10:00 PM",
  });

  await assertSucceeds(updateDoc(doc(ownerDb, "halls/eden"), { profile }));
  const serviceCatalog = [
    {
      id: "wedding_reception",
      category: "Wedding Events",
      name: "Wedding Reception",
      enabled: true,
      description: "",
      condition: "",
      ownerConfirmed: false,
    },
  ];
  await assertSucceeds(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: { ...profile, serviceCatalog },
    })
  );
  await assertFails(
    updateDoc(doc(adminDb, "halls/eden"), {
      profile: {
        ...profile,
        serviceCatalog: [
          { ...serviceCatalog[0], ownerConfirmed: true },
        ],
      },
    })
  );
  await assertSucceeds(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: {
        ...profile,
        serviceCatalog: [
          { ...serviceCatalog[0], ownerConfirmed: true },
        ],
      },
    })
  );
  await assertFails(
    updateDoc(doc(adminDb, "halls/eden"), {
      profile: {
        ...profile,
        serviceCatalog: [
          { ...serviceCatalog[0], enabled: false, ownerConfirmed: true },
        ],
      },
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: makeHallProfile({
        minimumCapacity: 301,
        maximumCapacity: 300,
      }),
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: makeHallProfile({ parkingCapacity: "150" }),
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: makeHallProfile({ venueDetailsVerified: "true" }),
    })
  );
  await assertFails(
    updateDoc(doc(adminDb, "halls/eden"), {
      profile: makeHallProfile({ venueDetailsVerified: true }),
    })
  );
  await assertSucceeds(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: { ...profile, venueDetailsVerified: true },
    })
  );
  await assertSucceeds(
    updateDoc(doc(adminDb, "halls/eden"), {
      profile: { ...profile, venueDetailsVerified: false },
    })
  );
  await assertFails(
    updateDoc(doc(otherOwnerDb, "halls/eden"), {
      profile: makeHallProfile({ area: "Different owner area" }),
    })
  );
  await assertFails(
    updateDoc(doc(customerDb, "halls/eden"), {
      profile: makeHallProfile(),
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: makeHallProfile({
        pricing: {
          perHeadCatering: null,
          hallRental: -1,
          decoration: null,
          serviceCharges: null,
          taxCharges: null,
          advanceBooking: null,
          totalPackage: null,
          packages: [],
        },
      }),
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: {
        ...makeHallProfile(),
        privateAdminSettings: true,
      },
    })
  );
});

test("Owner submissions require Admin review and edits reset approved sections", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/owner1"), {
      uid: "owner1",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/owner2"), {
      uid: "owner2",
      role: "hallOwner",
    });
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    await setDoc(doc(db, "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(db, "halls/eden"), {
      ownerId: "owner1",
      name: "Eden Marquee",
      city: "Peshawar",
      location: "Peshawar",
      description: "",
      imageUrl: "",
      ownerWhatsapp: "",
      isActive: true,
      isDeleted: false,
      isVerified: false,
      profile: makeHallProfile(),
    });
  });

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const otherOwnerDb = testEnv.authenticatedContext("owner2").firestore();
  const adminDb = testEnv.authenticatedContext("admin1").firestore();
  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const hallRef = doc(ownerDb, "halls/eden");
  const profile = makeHallProfile();
  const sections = {
    basicInfo: {
      status: "admin_verification_pending",
      ownerId: "owner1",
      adminId: "",
      reason: "",
      ownerConfirmedAt: serverTimestamp(),
      decidedAt: null,
    },
    venueDetails: {
      status: "admin_verification_pending",
      ownerId: "owner1",
      adminId: "",
      reason: "",
      ownerConfirmedAt: serverTimestamp(),
      decidedAt: null,
    },
    services: {
      status: "admin_verification_pending",
      ownerId: "owner1",
      adminId: "",
      reason: "",
      ownerConfirmedAt: serverTimestamp(),
      decidedAt: null,
    },
    pricing: {
      status: "admin_verification_pending",
      ownerId: "owner1",
      adminId: "",
      reason: "",
      ownerConfirmedAt: serverTimestamp(),
      decidedAt: null,
    },
    gallery: {
      status: "admin_verification_pending",
      ownerId: "owner1",
      adminId: "",
      reason: "",
      ownerConfirmedAt: serverTimestamp(),
      decidedAt: null,
    },
  };

  await assertSucceeds(
    updateDoc(hallRef, {
      profile: { ...profile, verificationSections: sections },
      isVerified: false,
    })
  );
  const submittedSnapshot = await getDoc(hallRef);
  const submittedProfile = submittedSnapshot.data().profile;
  const submittedSections = submittedProfile.verificationSections;
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: {
        ...submittedProfile,
        verificationSections: {
          ...submittedSections,
          services: {
            ...submittedSections.services,
            status: "verified",
          },
        },
      },
    })
  );
  await assertFails(
    updateDoc(doc(customerDb, "halls/eden"), {
      profile: { ...profile, services: ["Tampered service"] },
    })
  );
  await assertFails(
    updateDoc(doc(otherOwnerDb, "halls/eden"), {
      profile: { ...profile, services: ["Other owner update"] },
    })
  );

  await assertSucceeds(
    updateDoc(doc(adminDb, "halls/eden"), {
      profile: {
        ...submittedProfile,
        verificationSections: {
          ...submittedSections,
          services: {
            ...submittedSections.services,
            status: "verified",
            adminId: "admin1",
            decidedAt: serverTimestamp(),
            reason: "",
          },
        },
      },
      isVerified: false,
    })
  );

  const approvedSnapshot = await getDoc(doc(ownerDb, "halls/eden"));
  const approvedProfile = approvedSnapshot.data().profile;
  const approvedSections = approvedProfile.verificationSections;
  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      isVerified: true,
    })
  );
  await assertFails(
    updateDoc(doc(adminDb, "halls/eden"), {
      isVerified: true,
    })
  );
  await assertSucceeds(
    updateDoc(doc(adminDb, "halls/eden"), {
      profile: {
        ...approvedProfile,
        verificationSections: {
          ...approvedSections,
          venueDetails: {
            ...approvedSections.venueDetails,
            status: "needs_correction",
            adminId: "admin1",
            reason: "Confirm the capacity details.",
            decidedAt: serverTimestamp(),
          },
        },
      },
    })
  );
  const correctionSnapshot = await getDoc(doc(ownerDb, "halls/eden"));
  const correctionProfile = correctionSnapshot.data().profile;
  const correctionSections = correctionProfile.verificationSections;
  await assertSucceeds(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: {
        ...correctionProfile,
        verificationSections: {
          ...correctionSections,
          venueDetails: {
            status: "admin_verification_pending",
            ownerId: "owner1",
            adminId: "",
            reason: "",
            ownerConfirmedAt: serverTimestamp(),
            decidedAt: null,
          },
        },
      },
    })
  );

  await assertFails(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: {
        ...approvedProfile,
        serviceCatalog: [
          {
            id: "wedding_reception",
            category: "Wedding Events",
            name: "Wedding Reception",
            enabled: false,
            description: "",
            condition: "",
            ownerConfirmed: false,
          },
        ],
        verificationSections: {
          ...approvedSections,
          services: {
            ...approvedSections.services,
            status: "verified",
          },
        },
      },
      isVerified: false,
    })
  );
  await assertSucceeds(
    updateDoc(doc(ownerDb, "halls/eden"), {
      profile: {
        ...approvedProfile,
        serviceCatalog: [
          {
            id: "wedding_reception",
            category: "Wedding Events",
            name: "Wedding Reception",
            enabled: false,
            description: "",
            condition: "",
            ownerConfirmed: false,
          },
        ],
        verificationSections: {
          ...approvedSections,
          services: {
            status: "pending_reconfirmation",
            ownerId: "owner1",
            adminId: "",
            reason: "",
            ownerConfirmedAt: approvedSections.services.ownerConfirmedAt,
            decidedAt: null,
          },
        },
      },
      isVerified: false,
    })
  );
});

test("Customers cannot create bookings for suspended or archived halls", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "halls/active-hall"), {
      ownerId: "owner1",
      isActive: true,
      isDeleted: false,
    });
    await setDoc(doc(db, "halls/suspended-hall"), {
      ownerId: "owner1",
      isActive: false,
      isDeleted: false,
    });
    await setDoc(doc(db, "halls/archived-hall"), {
      ownerId: "owner1",
      isActive: false,
      isDeleted: true,
    });
  });

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const bookingData = (bookingId, hallId) => ({
    bookingId,
    userId: "customer1",
    ownerId: "owner1",
    hallId,
    status: "Pending",
    paymentStatus: "Unpaid",
    totalPrice: 100,
  });

  await assertSucceeds(
    setDoc(
      doc(customerDb, "bookings/active-booking"),
      bookingData("active-booking", "active-hall")
    )
  );
  await assertFails(
    setDoc(
      doc(customerDb, "bookings/suspended-booking"),
      bookingData("suspended-booking", "suspended-hall")
    )
  );
  await assertFails(
    setDoc(
      doc(customerDb, "bookings/archived-booking"),
      bookingData("archived-booking", "archived-hall")
    )
  );
});

test("Only admins can read and manage admin notifications", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    await setDoc(doc(context.firestore(), "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(context.firestore(), "admin_notifications/review1"), {
      title: "New Customer Review",
      message: "A customer submitted a review.",
      type: "review",
      actorUid: "customer1",
      isRead: false,
      createdAt: new Date(),
    });
  });

  const adminDb = testEnv.authenticatedContext("admin1").firestore();
  const customerDb = testEnv.authenticatedContext("customer1").firestore();

  await assertSucceeds(
    getDoc(doc(adminDb, "admin_notifications/review1"))
  );
  await assertFails(
    getDoc(doc(customerDb, "admin_notifications/review1"))
  );
  await assertFails(
    updateDoc(doc(customerDb, "admin_notifications/review1"), {
      isRead: true,
    })
  );
});

test("A signed-in user can create an admin notification for their own action", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), "users/customer1"), {
      uid: "customer1",
      role: "customer",
    });
    await setDoc(doc(context.firestore(), "reviews/review1"), {
      userId: "customer1",
      rating: 5,
      review: "Great wedding hall.",
    });
  });

  const db = testEnv.authenticatedContext("customer1").firestore();
  await assertSucceeds(
    addDoc(collection(db, "admin_notifications"), {
      title: "New Customer Review",
      message: "A customer submitted a review.",
      type: "review",
      relatedId: "review1",
      actorUid: "customer1",
      isRead: false,
      createdAt: new Date(),
    })
  );
  await assertFails(
    addDoc(collection(db, "admin_notifications"), {
      title: "Fake Admin Notification",
      message: "Forged notification.",
      type: "review",
      relatedId: "review1",
      actorUid: "another-user",
      isRead: false,
      createdAt: new Date(),
    })
  );
});

test("Approved bookings accept manual payments with optional proof only for their customer and owner", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "users/admin1"), {
      uid: "admin1",
      role: "admin",
    });
    await setDoc(doc(db, "bookings/booking1"), {
      bookingId: "booking1",
      userId: "customer1",
      ownerId: "owner1",
      status: "Approved",
      paymentStatus: "Pending",
      totalPrice: 100,
      hallId: "hall1",
    });
    await setDoc(doc(db, "bookings/booking2"), {
      bookingId: "booking2",
      userId: "customer2",
      ownerId: "owner2",
      status: "Approved",
      paymentStatus: "Pending",
      totalPrice: 100,
      hallId: "hall2",
    });
    await setDoc(doc(db, "bookings/booking3"), {
      bookingId: "booking3",
      userId: "customer1",
      ownerId: "owner1",
      status: "Approved",
      paymentStatus: "Pending",
      totalPrice: 100,
      hallId: "hall1",
    });
    await setDoc(doc(db, "system_config/payment_methods"), {
      bank_transfer: { enabled: true },
      easypaisa: { enabled: true },
      jazzcash: { enabled: true },
    });
  });

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const otherCustomerDb = testEnv.authenticatedContext("customer2").firestore();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const adminDb = testEnv.authenticatedContext("admin1").firestore();
  const paymentData = {
    bookingId: "booking1",
    customerId: "customer1",
    ownerId: "owner1",
    totalAmount: 100,
    commissionAmount: 3,
    ownerAmount: 97,
    hallId: "hall1",
    paymentMethod: "Bank Transfer",
    paymentStatus: "pending_verification",
    paymentMode: "manual_bank_transfer",
    transactionReference: "BANK-TXN-100",
    proofStoragePath: "payment_proofs/customer1/payment1/proof",
    createdAt: serverTimestamp(),
    submittedAt: serverTimestamp(),
  };

  await assertFails(
    updateDoc(doc(adminDb, "bookings/booking1"), {
      status: "Confirmed",
      paymentStatus: "Paid",
    })
  );

  await assertSucceeds(
    runTransaction(customerDb, async (transaction) => {
      transaction.set(doc(customerDb, "payments/payment1"), paymentData);
      transaction.update(doc(customerDb, "bookings/booking1"), {
        paymentStatus: "Pending Verification",
        paymentId: "payment1",
        updatedAt: serverTimestamp(),
      });
    })
  );
  const paymentWithoutProof = {
    ...paymentData,
    bookingId: "booking3",
  };
  delete paymentWithoutProof.proofStoragePath;
  await assertSucceeds(
    runTransaction(customerDb, async (transaction) => {
      transaction.set(
        doc(customerDb, "payments/payment3"),
        paymentWithoutProof
      );
      transaction.update(doc(customerDb, "bookings/booking3"), {
        paymentStatus: "Pending Verification",
        paymentId: "payment3",
        updatedAt: serverTimestamp(),
      });
    })
  );
  await assertFails(
    setDoc(doc(customerDb, "payments/payment-invalid-proof-path"), {
      ...paymentData,
      proofStoragePath: "payment_proofs/customer1/another-payment/proof",
    })
  );
  await assertFails(
    setDoc(doc(customerDb, "payments/payment2"), {
      ...paymentData,
      bookingId: "booking2",
      customerId: "customer1",
      ownerId: "owner2",
      proofStoragePath: "payment_proofs/customer1/payment2/proof",
    })
  );
  await assertSucceeds(getDoc(doc(ownerDb, "payments/payment1")));
  await assertSucceeds(getDoc(doc(adminDb, "payments/payment1")));
  await assertFails(getDoc(doc(otherCustomerDb, "payments/payment1")));
  await assertFails(
    updateDoc(doc(customerDb, "payments/payment1"), {
      paymentStatus: "success",
    })
  );
  await assertSucceeds(
    runTransaction(adminDb, async (transaction) => {
      transaction.update(doc(adminDb, "payments/payment1"), {
        paymentStatus: "success",
        reviewedBy: "admin1",
        reviewedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      });
      transaction.update(doc(adminDb, "bookings/booking1"), {
        status: "Confirmed",
        paymentStatus: "Paid",
        updatedAt: serverTimestamp(),
      });
    })
  );
});

test("Customer cannot read a newly generated payment document before creation", async () => {
  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  await assertFails(
    runTransaction(customerDb, (transaction) =>
      transaction.get(doc(customerDb, "payments/not-created-yet"))
    )
  );
});

test("Owner-manual payment transaction creates and links without reading the new payment document", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const ownerMethods = {
      easypaisa: {
        enabled: true,
        accountHolder: "Owner One",
        accountNumber: "03001234567",
        bankName: "",
        branchName: "",
        instructions: "",
      },
      jazzcash: {
        enabled: false,
        accountHolder: "",
        accountNumber: "",
        bankName: "",
        branchName: "",
        instructions: "",
      },
      bank_transfer: {
        enabled: false,
        accountHolder: "",
        accountNumber: "",
        bankName: "",
        branchName: "",
        instructions: "",
      },
    };
    const timestamp = Timestamp.fromDate(new Date("2026-01-01T00:00:00Z"));
    await setDoc(doc(db, "bookings/owner-manual-booking"), {
      userId: "customer1",
      ownerId: "owner1",
      hallId: "hall1",
      status: "Approved",
      paymentStatus: "Pending",
      totalPrice: 100,
    });
    await setDoc(doc(db, "owner_payment_methods/owner1"), {
      ...ownerMethods,
      version: 1,
      updatedAt: timestamp,
      updatedBy: "owner1",
    });
    await setDoc(
      doc(
        db,
        "bookings/owner-manual-booking/owner_payment_methods/current"
      ),
      {
        ...ownerMethods,
        configVersion: 1,
        updatedAt: timestamp,
      }
    );
    await setDoc(doc(db, "system_config/payment_methods"), {
      easypaisa: { enabled: true },
    });
  });

  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const ownerPaymentData = ({
    paymentId,
    totalAmount = 100,
    totalAmountPaise = 10000,
    commissionAmountPaise = 300,
    ownerSharePaise = 9700,
    includeLegacySplit = false,
  }) => ({
    bookingId: "owner-manual-booking",
    customerId: "customer1",
    ownerId: "owner1",
    hallId: "hall1",
    totalAmount,
    totalAmountPaise,
    commissionAmountPaise,
    ownerSharePaise,
    ...(includeLegacySplit
      ? { commissionAmount: 1, ownerAmount: 99 }
      : {}),
    paymentMethod: "Easypaisa",
    paymentStatus: "pending_verification",
    paymentMode: "owner_manual_easypaisa",
    senderNumber: "03001234567",
    transactionReference: "CUSTOMER-TXN-OWNER-MANUAL",
    createdAt: serverTimestamp(),
    submittedAt: serverTimestamp(),
  });
  const submitOwnerPayment = (paymentId, data) =>
    runTransaction(customerDb, async (transaction) => {
      transaction.set(
        doc(customerDb, `payments/${paymentId}`),
        ownerPaymentData({ paymentId, ...data })
      );
      transaction.update(doc(customerDb, "bookings/owner-manual-booking"), {
        paymentStatus: "Verification Pending",
        paymentId,
        updatedAt: serverTimestamp(),
      });
    });

  await assertFails(
    submitOwnerPayment("owner-manual-altered-split", {
      commissionAmountPaise: 301,
      ownerSharePaise: 9699,
    })
  );
  await assertFails(
    submitOwnerPayment("owner-manual-incorrect-total", {
      totalAmount: 101,
      totalAmountPaise: 10100,
      commissionAmountPaise: 303,
      ownerSharePaise: 9797,
    })
  );
  await assertFails(
    submitOwnerPayment("owner-manual-legacy-split", {
      includeLegacySplit: true,
    })
  );
  await assertSucceeds(
    submitOwnerPayment("owner-manual-payment", {})
  );

  await assertFails(
    updateDoc(doc(customerDb, "payments/owner-manual-payment"), {
      commissionAmountPaise: 0,
    })
  );
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  await assertFails(
    updateDoc(doc(ownerDb, "payments/owner-manual-payment"), {
      ownerSharePaise: 10000,
    })
  );
});

test("Owner approval reserves the pending date and notifies only participants", async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, "halls/hall1"), { ownerId: "owner1" });
    await setDoc(doc(db, "bookings/booking-approval"), {
      bookingId: "booking-approval",
      userId: "customer1",
      ownerId: "owner1",
      hallId: "hall1",
      status: "Pending",
      paymentStatus: "Unpaid",
    });
    await setDoc(doc(db, "availability/hall1_2026-12-30"), {
      hallId: "hall1",
      ownerId: "owner1",
      bookingId: "booking-approval",
      status: "Pending",
    });
  });

  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  await assertSucceeds(
    runTransaction(ownerDb, async (transaction) => {
      transaction.update(doc(ownerDb, "bookings/booking-approval"), {
        status: "Approved",
        paymentStatus: "Pending",
        updatedAt: new Date(),
      });
      transaction.update(doc(ownerDb, "availability/hall1_2026-12-30"), {
        status: "Booked",
        updatedAt: new Date(),
      });
    })
  );
  await assertSucceeds(
    addDoc(collection(ownerDb, "users/customer1/notifications"), {
      userId: "customer1",
      title: "Booking approved",
      message: "Your booking is approved.",
      type: "booking_approved",
      bookingId: "booking-approval",
      hallId: "hall1",
      isRead: false,
      createdAt: new Date(),
    })
  );
  await assertFails(
    addDoc(collection(ownerDb, "users/other-user/notifications"), {
      userId: "other-user",
      title: "Forged booking update",
      message: "Not related to this booking.",
      type: "booking_approved",
      bookingId: "booking-approval",
      hallId: "hall1",
      isRead: false,
      createdAt: new Date(),
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "bookings/booking-approval"), {
      paymentStatus: "Paid",
    })
  );
});

test("Owner payment approval atomically creates the exact 97/3 commission split", async () => {
  await seedAwaitingOwnerPayment();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();

  await assertSucceeds(approveOwnerPayment(ownerDb));

  const commission = await getDoc(doc(ownerDb, "commissions/booking1"));
  expect(commission.data()).toMatchObject({
    totalBookingAmountPaise: 5100000,
    ownerSharePaise: 4947000,
    commissionAmountPaise: 153000,
    commissionRate: 3,
    paymentId: "payment1",
    customerPaymentStatus: "success",
  });
  await assertFails(approveOwnerPayment(ownerDb));
});

test("Owner cannot create an invalid or duplicate commission or verify another owner's payment", async () => {
  await seedAwaitingOwnerPayment();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const otherOwnerDb = testEnv.authenticatedContext("owner2").firestore();

  await assertFails(approveOwnerPayment(ownerDb, makeCommissionData({
    commissionAmountPaise: 1,
  })));
  await assertFails(approveOwnerPayment(otherOwnerDb));

  await assertSucceeds(approveOwnerPayment(ownerDb));
  await assertFails(
    updateDoc(doc(ownerDb, "commissions/booking1"), {
      commissionAmountPaise: 1,
      ownerSharePaise: 5099999,
    })
  );
});

async function submitSettlement(ownerDb, {
  settlementId = "settlement1",
  amountPaise = 50000,
  paymentMethod = "Easypaisa",
} = {}) {
  await runTransaction(ownerDb, async (transaction) => {
    const commissionRef = doc(ownerDb, "commissions/booking1");
    const settlementRef = doc(ownerDb, `settlements/${settlementId}`);
    const commissionSnapshot = await transaction.get(commissionRef);
    if (!commissionSnapshot.exists()) {
      throw new Error("Commission fixture is missing");
    }

    transaction.update(commissionRef, {
      pendingSettlementId: settlementId,
      pendingAmountPaise: amountPaise,
      status: "submitted",
      commissionStatus: "submitted",
      updatedAt: serverTimestamp(),
    });
    transaction.set(settlementRef, {
      settlementId,
      commissionId: "booking1",
      bookingId: "booking1",
      ownerId: "owner1",
      amountPaise,
      paymentMethod,
      senderAccount: "03001234567",
      transactionReference: `OWNER-TXN-${settlementId}`,
      paymentNote: "Settlement test",
      status: "pending_verification",
      submittedAt: serverTimestamp(),
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
  });
}

async function reviewSettlement(adminDb, {
  settlementId = "settlement1",
  status = "received",
  rejectionReason,
} = {}) {
  await runTransaction(adminDb, async (transaction) => {
    const commissionRef = doc(adminDb, "commissions/booking1");
    const settlementRef = doc(adminDb, `settlements/${settlementId}`);
    const settlementSnapshot = await transaction.get(settlementRef);
    const commissionSnapshot = await transaction.get(commissionRef);
    const settlement = settlementSnapshot.data();
    const commission = commissionSnapshot.data();

    transaction.update(settlementRef, {
      status,
      reviewedBy: "admin1",
      reviewedAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      ...(status === "received"
        ? { verifiedBy: "admin1" }
        : { rejectionReason }),
    });
    transaction.update(commissionRef, {
      ...(status === "received"
        ? {
            receivedAmountPaise:
              commission.receivedAmountPaise + settlement.amountPaise,
            status:
              commission.receivedAmountPaise + settlement.amountPaise ===
              commission.commissionAmountPaise
                ? "received"
                : "partially_received",
            commissionStatus:
              commission.receivedAmountPaise + settlement.amountPaise ===
              commission.commissionAmountPaise
                ? "received"
                : "partially_received",
            ...(commission.receivedAmountPaise + settlement.amountPaise ===
            commission.commissionAmountPaise
              ? { verifiedBy: "admin1", verifiedAt: serverTimestamp() }
              : {}),
          }
        : {
            status:
              commission.receivedAmountPaise > 0
                ? "partially_received"
                : "pending",
            commissionStatus:
              commission.receivedAmountPaise > 0
                ? "partially_received"
                : "pending",
          }),
      pendingSettlementId: "",
      pendingAmountPaise: 0,
      updatedAt: serverTimestamp(),
    });
  });
}

test("Owner settlement reserves only outstanding funds and Admin approval marks actual receipt", async () => {
  await seedVerifiedCommission();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const adminDb = testEnv.authenticatedContext("admin1").firestore();

  await assertSucceeds(submitSettlement(ownerDb));
  await assertFails(
    submitSettlement(ownerDb, {
      settlementId: "settlement2",
      amountPaise: 1,
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "commissions/booking1"), {
      receivedAmountPaise: 153000,
      pendingSettlementId: "",
      pendingAmountPaise: 0,
      status: "received",
      commissionStatus: "received",
    })
  );
  await assertFails(
    updateDoc(doc(ownerDb, "settlements/settlement1"), {
      status: "received",
      verifiedBy: "owner1",
    })
  );

  await assertSucceeds(reviewSettlement(adminDb));
  const commission = await getDoc(doc(adminDb, "commissions/booking1"));
  expect(commission.data()).toMatchObject({
    receivedAmountPaise: 50000,
    pendingSettlementId: "",
    pendingAmountPaise: 0,
    status: "partially_received",
    commissionStatus: "partially_received",
  });

  await assertFails(
    submitSettlement(ownerDb, {
      settlementId: "settlement-overpay",
      amountPaise: 103001,
    })
  );
  await assertSucceeds(
    submitSettlement(ownerDb, {
      settlementId: "settlement-final",
      amountPaise: 103000,
    })
  );
  await assertSucceeds(
    reviewSettlement(adminDb, { settlementId: "settlement-final" })
  );
  const completed = await getDoc(doc(adminDb, "commissions/booking1"));
  expect(completed.data()).toMatchObject({
    receivedAmountPaise: 153000,
    status: "received",
    commissionStatus: "received",
    verifiedBy: "admin1",
  });
});

test("Admin rejection releases a pending settlement without recording funds received", async () => {
  await seedVerifiedCommission();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const adminDb = testEnv.authenticatedContext("admin1").firestore();

  await assertSucceeds(submitSettlement(ownerDb, { amountPaise: 153000 }));
  await assertSucceeds(
    reviewSettlement(adminDb, {
      status: "rejected",
      rejectionReason: "Transfer could not be located.",
    })
  );

  const commission = await getDoc(doc(adminDb, "commissions/booking1"));
  const settlement = await getDoc(doc(adminDb, "settlements/settlement1"));
  expect(commission.data()).toMatchObject({
    receivedAmountPaise: 0,
    pendingSettlementId: "",
    pendingAmountPaise: 0,
    status: "pending",
  });
  expect(settlement.data()).toMatchObject({
    status: "rejected",
    rejectionReason: "Transfer could not be located.",
    reviewedBy: "admin1",
  });
});

test("Financial records are private to the assigned Owner and Admin", async () => {
  await seedVerifiedCommission();
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();
  const otherOwnerDb = testEnv.authenticatedContext("owner2").firestore();
  const customerDb = testEnv.authenticatedContext("customer1").firestore();
  const adminDb = testEnv.authenticatedContext("admin1").firestore();

  await assertSucceeds(getDoc(doc(ownerDb, "commissions/booking1")));
  await assertSucceeds(getDoc(doc(adminDb, "commissions/booking1")));
  await assertFails(getDoc(doc(otherOwnerDb, "commissions/booking1")));
  await assertFails(getDoc(doc(customerDb, "commissions/booking1")));
  await assertFails(getDoc(doc(customerDb, "settlements/settlement1")));
});

test("Owner cannot submit settlement without configured Admin receiving details", async () => {
  await seedVerifiedCommission();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), "system_config/payment_methods"), {
      "easypaisa.accountNumber": "",
    });
  });
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();

  await assertFails(submitSettlement(ownerDb));
});

test("Owner cannot create a duplicate while an unreserved legacy settlement is pending", async () => {
  await seedVerifiedCommission();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), "commissions/booking1"), {
      status: "submitted",
      commissionStatus: "submitted",
    });
  });
  const ownerDb = testEnv.authenticatedContext("owner1").firestore();

  await assertFails(submitSettlement(ownerDb));
});
