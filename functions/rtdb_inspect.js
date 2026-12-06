/**
 * Inspect RTDB top-level structure
 * Run: node rtdb_inspect.js
 */
const admin = require('firebase-admin');
const serviceAccount = require('./serviceAccountKey.json');

admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: 'https://jubileemaishafiti-default-rtdb.firebaseio.com',
});

const rtdb = admin.database();

async function inspect() {
  const root = await rtdb.ref('/').get();
  if (!root.exists()) { console.log('RTDB root is empty'); process.exit(0); }

  console.log('\n=== RTDB top-level keys and child counts ===\n');
  root.forEach(child => {
    const val = child.val();
    const count = (val && typeof val === 'object') ? Object.keys(val).length : '(primitive)';
    console.log(`  ${child.key}/  →  ${count} children`);

    // Print child keys for small nodes
    if (typeof count === 'number' && count <= 10) {
      Object.keys(val).forEach(k => {
        const grandVal = val[k];
        const grandCount = (grandVal && typeof grandVal === 'object')
          ? `${Object.keys(grandVal).length} children`
          : JSON.stringify(grandVal).slice(0, 60);
        console.log(`      ${k}  →  ${grandCount}`);
      });
    }
    console.log();
  });
  process.exit(0);
}

inspect().catch(err => { console.error(err.message); process.exit(1); });
