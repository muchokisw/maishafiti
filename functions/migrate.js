/**
 * RTDB → Firestore One-Time Migration Script
 *
 * SETUP:
 *   1. Go to Firebase Console → Project Settings → Service Accounts
 *   2. Click "Generate new private key" → save as functions/serviceAccountKey.json
 *   3. Run from the functions/ directory:
 *        node migrate.js
 *
 * Safe to re-run: existing Firestore docs are overwritten with RTDB data.
 * If a RTDB node is empty/missing, it is silently skipped.
 *
 * IMPORTANT: DataSnapshot.forEach() cancels iteration if the callback returns
 * a truthy value. Array.push() returns the new length (truthy), so all forEach
 * callbacks use `void ops.push(...)` to always return undefined.
 */

const admin = require('firebase-admin');
const serviceAccount = require('./serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://jubileemaishafiti-default-rtdb.firebaseio.com',
});

const fs = admin.firestore();
const rtdb = admin.database();
let totalWrites = 0;

// ── Batch writer (max 450 ops per commit) ────────────────────────────────────
async function writeBatches(ops) {
  if (!ops.length) return;
  const SIZE = 450;
  for (let i = 0; i < ops.length; i += SIZE) {
    const batch = fs.batch();
    ops.slice(i, i + SIZE).forEach(({ ref, data }) => batch.set(ref, toDoc(data)));
    await batch.commit();
    totalWrites += Math.min(SIZE, ops.length - i);
  }
}

// ── Helpers ──────────────────────────────────────────────────────────────────
function col(path) { return fs.collection(path); }

// Normalize an RTDB value to a plain object Firestore can accept.
// RTDB often stores boolean flags (true) or numbers for membership/like nodes.
function toDoc(val) {
  if (val === null || val === undefined) return {};
  if (typeof val !== 'object' || Array.isArray(val)) return { value: val };
  return val;
}

// ── Step 1: policies, posts ───────────────────────────────────────────────────
async function migratePolicies() {
  console.log('policies...');
  const snap = await rtdb.ref('policies').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('policies').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migratePosts() {
  console.log('posts...');
  const snap = await rtdb.ref('posts').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('posts').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 2: users, socialUsers, settings ─────────────────────────────────────
async function migrateUsers() {
  console.log('users...');
  const snap = await rtdb.ref('users').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('users').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateSocialUsers() {
  console.log('socialUsers...');
  const snap = await rtdb.ref('socialUsers').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('socialUsers').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateSettings() {
  console.log('settings...');
  const snap = await rtdb.ref('settings').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('settings').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 3: payments, pesapalTransactions, userSubscriptions, issuedPolicies ──
async function migratePayments() {
  console.log('payments...');
  const snap = await rtdb.ref('payments').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(pSnap =>
      void ops.push({ ref: col('payments').doc(userSnap.key).collection('records').doc(pSnap.key), data: pSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migratePesapalTransactions() {
  console.log('pesapalTransactions...');
  const snap = await rtdb.ref('pesapalTransactions').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('pesapalTransactions').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateUserSubscriptions() {
  console.log('userSubscriptions...');
  const snap = await rtdb.ref('userSubscriptions').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(sSnap =>
      void ops.push({ ref: col('userSubscriptions').doc(userSnap.key).collection('records').doc(sSnap.key), data: sSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateIssuedPolicies() {
  console.log('issuedPolicies...');
  const snap = await rtdb.ref('issuedPolicies').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(pSnap =>
      void ops.push({ ref: col('issuedPolicies').doc(userSnap.key).collection('records').doc(pSnap.key), data: pSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 4: dailyLogs, liveSessions, loggedSessions, devices ─────────────────
async function migrateDailyLogs() {
  console.log('dailyLogs...');
  const snap = await rtdb.ref('dailyLogs').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(dateSnap =>
      void ops.push({ ref: col('dailyLogs').doc(userSnap.key).collection('entries').doc(dateSnap.key), data: dateSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateLiveSessions() {
  console.log('liveSessions...');
  const snap = await rtdb.ref('liveSessions').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(sSnap =>
      void ops.push({ ref: col('liveSessions').doc(userSnap.key).collection('sessions').doc(sSnap.key), data: sSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateLoggedSessions() {
  console.log('loggedSessions...');
  const snap = await rtdb.ref('loggedSessions').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(sSnap =>
      void ops.push({ ref: col('loggedSessions').doc(userSnap.key).collection('entries').doc(sSnap.key), data: sSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateDevices() {
  console.log('devices...');
  const snap = await rtdb.ref('devices').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(dSnap =>
      void ops.push({ ref: col('devices').doc(userSnap.key).collection('items').doc(dSnap.key), data: dSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 5: socialPosts, comments, postLikes, feed ───────────────────────────
// RTDB: socialPosts/{userId}/{postId} — userId IS the authorId (not stored in value)
// Firestore: socialPosts/{postId} with authorId injected
async function migrateSocialPosts() {
  console.log('socialPosts...');
  const snap = await rtdb.ref('socialPosts').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap => {
    const authorId = userSnap.key;
    userSnap.forEach(postSnap =>
      void ops.push({ ref: col('socialPosts').doc(postSnap.key), data: { authorId, ...toDoc(postSnap.val()) } })
    );
  });
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateComments() {
  console.log('comments...');
  const snap = await rtdb.ref('comments').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(postSnap =>
    postSnap.forEach(cSnap =>
      void ops.push({ ref: col('comments').doc(postSnap.key).collection('entries').doc(cSnap.key), data: cSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migratePostLikes() {
  console.log('postLikes...');
  const snap = await rtdb.ref('postLikes').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(postSnap =>
    postSnap.forEach(uSnap =>
      void ops.push({ ref: col('postLikes').doc(postSnap.key).collection('likes').doc(uSnap.key), data: uSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateFeed() {
  console.log('feed...');
  const snap = await rtdb.ref('feed').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(pSnap =>
      void ops.push({ ref: col('feed').doc(userSnap.key).collection('entries').doc(pSnap.key), data: pSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 6: messages, conversations, supportMessages, supportConversations ────
async function migrateMessages() {
  console.log('messages...');
  const snap = await rtdb.ref('messages').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(convSnap =>
    convSnap.forEach(msgSnap =>
      void ops.push({ ref: col('messages').doc(convSnap.key).collection('entries').doc(msgSnap.key), data: msgSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateConversations() {
  console.log('conversations...');
  const snap = await rtdb.ref('conversations').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(convSnap =>
      void ops.push({ ref: col('conversations').doc(userSnap.key).collection('chats').doc(convSnap.key), data: convSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateSupportMessages() {
  console.log('supportMessages...');
  const snap = await rtdb.ref('supportMessages').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(convSnap =>
    convSnap.forEach(msgSnap =>
      void ops.push({ ref: col('supportMessages').doc(convSnap.key).collection('entries').doc(msgSnap.key), data: msgSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateSupportConversations() {
  console.log('supportConversations...');
  const snap = await rtdb.ref('supportConversations').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(convSnap =>
      void ops.push({ ref: col('supportConversations').doc(userSnap.key).collection('chats').doc(convSnap.key), data: convSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 7: friends, friendRequests, groups, groupMembers, groupFeed,
//            challenges, challengeParticipants, leaderboard ──────────────────

// RTDB: friends/{userId}/{friendId}: {since} or true
// Firestore: friends/{userId}/list/{friendId}: {since}
async function migrateFriends() {
  console.log('friends...');
  const snap = await rtdb.ref('friends').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(friendSnap => {
      const val = friendSnap.val();
      const since = (val && typeof val === 'object' && val.since) ? val.since : 0;
      ops.push({ ref: col('friends').doc(userSnap.key).collection('list').doc(friendSnap.key), data: { since } });
    })
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// RTDB: friendRequests/{toUserId}/{fromUserId}: {sentAt, status}
// Firestore: friendRequests/{toUserId}_{fromUserId}: {toUserId, fromUserId, sentAt, status}
async function migrateFriendRequests() {
  console.log('friendRequests...');
  const snap = await rtdb.ref('friendRequests').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(toSnap =>
    toSnap.forEach(fromSnap => {
      const val = fromSnap.val() || {};
      ops.push({
        ref: col('friendRequests').doc(`${toSnap.key}_${fromSnap.key}`),
        data: { toUserId: toSnap.key, fromUserId: fromSnap.key, sentAt: val.sentAt || 0, status: val.status || 'pending' },
      });
    })
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateGroups() {
  console.log('groups...');
  const snap = await rtdb.ref('groups').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('groups').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// RTDB: groupMembers/{groupId}/{userId}: {isActive, role, joinedAt?, requestedAt?}
// Firestore: groupMembers/{groupId}_{userId}: {groupId, userId, ...fields}
async function migrateGroupMembers() {
  console.log('groupMembers...');
  const snap = await rtdb.ref('groupMembers').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(groupSnap =>
    groupSnap.forEach(memberSnap =>
      void ops.push({
        ref: col('groupMembers').doc(`${groupSnap.key}_${memberSnap.key}`),
        data: { groupId: groupSnap.key, userId: memberSnap.key, ...toDoc(memberSnap.val()) },
      })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// RTDB: groupFeed/{groupId}/{postId}: {createdAt, authorId?}
// Firestore: groupFeed/{groupId}_{postId}: {groupId, postId, ...fields}
async function migrateGroupFeed() {
  console.log('groupFeed...');
  const snap = await rtdb.ref('groupFeed').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(groupSnap =>
    groupSnap.forEach(postSnap =>
      void ops.push({
        ref: col('groupFeed').doc(`${groupSnap.key}_${postSnap.key}`),
        data: { groupId: groupSnap.key, postId: postSnap.key, ...toDoc(postSnap.val()) },
      })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateChallenges() {
  console.log('challenges...');
  const snap = await rtdb.ref('challenges').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('challenges').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// RTDB: challengeParticipants/{challengeId}/{userId}: {completed, currentValue, joinedAt}
// Firestore: challengeParticipants/{challengeId}_{userId}: {challengeId, userId, ...fields}
async function migrateChallengeParticipants() {
  console.log('challengeParticipants...');
  const snap = await rtdb.ref('challengeParticipants').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(cSnap =>
    cSnap.forEach(uSnap =>
      void ops.push({
        ref: col('challengeParticipants').doc(`${cSnap.key}_${uSnap.key}`),
        data: { challengeId: cSnap.key, userId: uSnap.key, ...toDoc(uSnap.val()) },
      })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// RTDB: leaderboard/{challengeId}/{userId}: {rank, updatedAt, value}
// Firestore: leaderboard/{challengeId}_{userId}: {challengeId, userId, ...fields}
async function migrateLeaderboard() {
  console.log('leaderboard...');
  const snap = await rtdb.ref('leaderboard').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(cSnap =>
    cSnap.forEach(uSnap =>
      void ops.push({
        ref: col('leaderboard').doc(`${cSnap.key}_${uSnap.key}`),
        data: { challengeId: cSnap.key, userId: uSnap.key, ...toDoc(uSnap.val()) },
      })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 8: notifications, dailyGoals ────────────────────────────────────────

// RTDB: notifications/{userId}/{notifId}: {type, title, body, ...}
// Firestore: notifications/{userId}/items/{notifId}: same fields
async function migrateNotifications() {
  console.log('notifications...');
  const snap = await rtdb.ref('notifications').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(userSnap =>
    userSnap.forEach(notifSnap =>
      void ops.push({ ref: col('notifications').doc(userSnap.key).collection('items').doc(notifSnap.key), data: notifSnap.val() })
    )
  );
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateDailyGoals() {
  console.log('dailyGoals...');
  const snap = await rtdb.ref('dailyGoals').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('dailyGoals').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Step 9: chats, feedback, roundRobin, supportIndex ────────────────────────

// RTDB: chats/{userId}/{sessionId}: {title, timestamp, isPinned, messages: {...}}
// Firestore: chats/{userId}/sessions/{sessionId}: {title, timestamp, isPinned}
//            chats/{userId}/sessions/{sessionId}/messages/{msgId}: {user, model, timestamp}
async function migrateChats() {
  console.log('chats...');
  const snap = await rtdb.ref('chats').get();
  if (!snap.exists()) return;
  const sessionOps = [];
  const msgOps = [];
  snap.forEach(userSnap => {
    const userId = userSnap.key;
    userSnap.forEach(sessionSnap => {
      const sessionId = sessionSnap.key;
      const { messages, ...sessionData } = sessionSnap.val() || {};
      sessionOps.push({
        ref: col('chats').doc(userId).collection('sessions').doc(sessionId),
        data: sessionData,
      });
      if (messages && typeof messages === 'object') {
        Object.entries(messages).forEach(([msgId, msgVal]) =>
          msgOps.push({
            ref: col('chats').doc(userId).collection('sessions').doc(sessionId).collection('messages').doc(msgId),
            data: msgVal || {},
          })
        );
      }
    });
  });
  await writeBatches(sessionOps);
  await writeBatches(msgOps);
  console.log(`  ${sessionOps.length} sessions, ${msgOps.length} messages`);
}

async function migrateFeedback() {
  console.log('feedback...');
  const snap = await rtdb.ref('feedback').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('feedback').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// RTDB: roundRobin/support/{userId}: {active, lastAssignedAt}
// Firestore: roundRobin/{userId}: {active, lastAssignedAt}
async function migrateRoundRobin() {
  console.log('roundRobin...');
  const snap = await rtdb.ref('roundRobin/support').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('roundRobin').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

async function migrateSupportIndex() {
  console.log('supportIndex...');
  const snap = await rtdb.ref('supportIndex').get();
  if (!snap.exists()) return;
  const ops = [];
  snap.forEach(s => void ops.push({ ref: col('supportIndex').doc(s.key), data: s.val() }));
  await writeBatches(ops);
  console.log(`  ${ops.length} docs`);
}

// ── Main ─────────────────────────────────────────────────────────────────────
async function main() {
  console.log('Starting RTDB → Firestore migration...\n');
  const start = Date.now();

  // Step 1
  await migratePolicies();
  await migratePosts();
  // Step 2
  await migrateUsers();
  await migrateSocialUsers();
  await migrateSettings();
  // Step 3
  await migratePayments();
  await migratePesapalTransactions();
  await migrateUserSubscriptions();
  await migrateIssuedPolicies();
  // Step 4
  await migrateDailyLogs();
  await migrateLiveSessions();
  await migrateLoggedSessions();
  await migrateDevices();
  // Step 5
  await migrateSocialPosts();
  await migrateComments();
  await migratePostLikes();
  await migrateFeed();
  // Step 6
  await migrateMessages();
  await migrateConversations();
  await migrateSupportMessages();
  await migrateSupportConversations();
  // Step 7
  await migrateFriends();
  await migrateFriendRequests();
  await migrateGroups();
  await migrateGroupMembers();
  await migrateGroupFeed();
  await migrateChallenges();
  await migrateChallengeParticipants();
  await migrateLeaderboard();
  // Step 8
  await migrateNotifications();
  await migrateDailyGoals();
  // Step 9
  await migrateChats();
  await migrateFeedback();
  await migrateRoundRobin();
  await migrateSupportIndex();

  const elapsed = ((Date.now() - start) / 1000).toFixed(1);
  console.log(`\n✓ Done — ${totalWrites} documents written in ${elapsed}s`);
  process.exit(0);
}

main().catch(err => {
  console.error('\n✗ Migration failed:', err.message);
  process.exit(1);
});

