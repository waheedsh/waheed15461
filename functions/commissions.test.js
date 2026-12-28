const test = require('node:test');
const assert = require('node:assert/strict');
const { rupeesToPaise, splitPaise } = require('./commissions');

test('calculates 3 percent commission exactly for Rs. 51,000', () => {
  const amountPaise = rupeesToPaise(51000);
  const split = splitPaise(amountPaise);
  assert.equal(split.commissionPaise, 153000);
  assert.equal(split.ownerSharePaise, 4947000);
});

test('calculates 3 percent commission exactly for Rs. 100,000', () => {
  const amountPaise = rupeesToPaise(100000);
  const split = splitPaise(amountPaise);
  assert.equal(split.commissionPaise, 300000);
  assert.equal(split.ownerSharePaise, 9700000);
});

test('rounds commission to the nearest paisa and preserves the total', () => {
  const amountPaise = rupeesToPaise(10.17);
  const split = splitPaise(amountPaise);

  assert.equal(split.commissionPaise, 31);
  assert.equal(split.ownerSharePaise, 986);
  assert.equal(split.commissionPaise + split.ownerSharePaise, amountPaise);
});
