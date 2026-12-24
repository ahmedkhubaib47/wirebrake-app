# Family alerts

Two linked phones. One tap says "I need help"; the other answers STOP or
calls. The app part is finished, but it needs a server to pass alerts
between phones. Until one is set, "Ask my family" sends an ordinary text.

## What to set up

| Step | Needed for | Without it |
|---|---|---|
| 1. A server | Any family alert | The feature asks for a server address |
| 2. Firebase | Alerts right away while the app is closed | Alerts can take 15 minutes or longer |

These steps have not been run on a live Google account yet. Costs depend on
the host: check its price page first, because step 1 keeps one server
running all the time.

### 1. The server (Google Cloud Run)

Any host that runs a Docker image over HTTPS works. On Google Cloud, from
the repository folder:

```bash
REGION=us-east1
PROJECT=your-project-id
IMAGE=$REGION-docker.pkg.dev/$PROJECT/wirebrake/backend

gcloud config set project $PROJECT
gcloud services enable run.googleapis.com cloudbuild.googleapis.com \
  artifactregistry.googleapis.com fcm.googleapis.com
gcloud artifacts repositories create wirebrake \
  --repository-format=docker --location=$REGION
gcloud builds submit --config backend/cloudbuild.yaml \
  --substitutions _IMAGE=$IMAGE .
gcloud run deploy wirebrake --image $IMAGE --region $REGION \
  --allow-unauthenticated --min-instances 1 --max-instances 1 \
  --set-env-vars "WIREBRAKE_API_KEYS=$(openssl rand -hex 32),WIREBRAKE_FAMILY_CODE_PEPPER=$(openssl rand -hex 32)"
```

- Exactly one instance: the database is a file inside it.
- Google may restart the instance and lose that file. The phones notice and
  link again by themselves, but an alert sent in between can be lost. For
  real users, use a host with a permanent disk and set
  `WIREBRAKE_FAMILY_DB_PATH` to a file on it.
- Keep the pepper. Changing it breaks every link until the phones rejoin.
- The privacy policy says internet addresses are not recorded, so turn off
  Google's own request log:

```bash
gcloud logging sinks update _Default \
  --add-exclusion=name=no-requests,filter='logName:"run.googleapis.com%2Frequests"'
```

Check it: `curl https://YOUR-SERVER/health` answers `"status":"ok"`.

Then in GitHub, open **Settings > Secrets and variables > Actions >
Variables**, add `WIREBRAKE_FAMILY_URL` with the server address, and run the
Android build again.

### 2. Firebase (instant alerts)

1. In the [Firebase console](https://console.firebase.google.com), add
   Firebase to the same Google Cloud project. Google Analytics is not
   needed.
2. Add an Android app with the package name `com.wirebrake.app`. Download
   `google-services.json`, but do not add it to the repository.
3. Copy four values from it into GitHub Actions **Variables**:

| Variable | Where it is in the file |
|---|---|
| `WIREBRAKE_FIREBASE_PROJECT_ID` | `project_info.project_id` |
| `WIREBRAKE_FIREBASE_SENDER_ID` | `project_info.project_number` |
| `WIREBRAKE_FIREBASE_APP_ID` | `client[0].client_info.mobilesdk_app_id` |
| `WIREBRAKE_FIREBASE_API_KEY` | `client[0].api_key[0].current_key` |

4. Let the server send:

```bash
gcloud projects add-iam-policy-binding $PROJECT \
  --member "serviceAccount:$(gcloud projects describe $PROJECT --format='value(projectNumber)')-compute@developer.gserviceaccount.com" \
  --role roles/firebasecloudmessaging.admin
gcloud run services update wirebrake --region $REGION \
  --update-env-vars WIREBRAKE_FCM_PROJECT=$PROJECT
```

On a host outside Google, also set `WIREBRAKE_FCM_SERVICE_ACCOUNT` to the
JSON of a service account with that role. Treat it as a password.

5. Build again. The Family alerts screen then says alerts reach the phone
   right away.

## How it is kept safe

- The phones share a random secret by QR code or text. The server receives
  only a hash of it, so it cannot fake an alert or an answer: the phones
  check a signature on every event.
- A link holds two phones. A leaked code cannot add a third.
- There is no "ok to pay" answer. A wrong tap, or a scammer holding the
  family member's phone, cannot approve a payment.
- The server stores two random phone ids, the word sent (help, stop...), a
  rough amount, the way of paying, the time, and a push address. Alerts are
  deleted after 7 days. Unknown fields are refused.
- A push holds no content. It only makes the phone look for new events.
- Alerts are sent by a tap. Sending without a tap is off until the user
  turns it on, and is sent at most once in 30 minutes for each kind.

## Limits

- An alert is not an emergency service. The app always says to call too.
- Phones that restrict background work can delay the 15-minute check.
- iPhone: alerts and answers appear only while the app is open.
- If a phone loses its data, make a new code.
