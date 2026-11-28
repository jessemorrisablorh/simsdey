# Simsdey Cloudflare Telecom Worker Setup

This Cloudflare Worker handles inbound SMS and Voice Calls from Telnyx and saves them to your Firebase Firestore database in real-time. It runs on Cloudflare's global edge network for free (100,000 requests/day).

---

### Step 1: Download your Firebase Service Account Key
1. Go to **[Firebase Console -> Project Settings -> Service Accounts](https://console.firebase.google.com/project/simsdey/settings/serviceaccounts/adminsdk)**.
2. Click **Generate new private key**.
3. A `.json` file will download to your computer.
4. Open the `.json` file in a text editor and copy all the text.

---

### Step 2: Create Worker in Cloudflare Dashboard
1. Log in to **[dash.cloudflare.com](https://dash.cloudflare.com/)**.
2. In the left sidebar, click **Workers & Pages**.
3. Click **Create application** (or **Create Worker**).
4. Give it a name: `simsdey-telecom` and click **Deploy**.
5. Click **Edit code** (in-browser code editor opens).
6. Delete the default code and replace it with the entire contents of [`worker.js`](worker.js).
7. Click **Deploy** (top right).

---

### Step 3: Add the Secret Variable
1. Go back to the Worker's overview page in Cloudflare.
2. Click the **Settings** tab -> **Variables and Secrets**.
3. Under **Secrets**, click **Add**.
4. Set the name to: `FIREBASE_SERVICE_ACCOUNT`
5. Paste the entire JSON content from your downloaded Firebase key file.
6. Click **Deploy**.

---

### Step 4: Configure Telnyx Webhook URLs
Your live worker will have a URL like:
`https://simsdey-telecom.<your-subdomain>.workers.dev`

In your **Telnyx Mission Control Portal**:
- **Inbound SMS Webhook URL**:
  `https://simsdey-telecom.<your-subdomain>.workers.dev/webhooks/sms`
- **Inbound Call Webhook URL**:
  `https://simsdey-telecom.<your-subdomain>.workers.dev/webhooks/call`

Both endpoints accept Telnyx webhook deliveries and write directly to Firestore!
