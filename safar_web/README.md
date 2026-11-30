# SAFAR Web — Lightweight Anonymous Vehicle Alert Portal

A fast, lightweight, and modern **HTML5 / CSS3 / Vanilla JavaScript** web portal for **SAFAR (Safe Anonymous Feedback & Alert Relay)**.

This web application operates alongside the existing SAFAR Flutter mobile app and connects directly to the same Python Flask backend and TiDB Cloud database.

---

## 🌟 Key Features

### 1. ⚡ Quick Safety Alerts (No Account Needed)
- **Zero Friction**: Anyone on the street who spots a vehicle issue can search the vehicle registration number (e.g. `MH01AB1234`).
- **Live Database Check**: Automatically validates if the vehicle is registered on SAFAR via `/api/v1/vehicles/lookup`.
- **Masked Privacy**: Displays masked registration (`MH01••34`), vehicle make, and color to preserve owner confidentiality.
- **Pre-Defined One-Click Alerts**:
  - 🚪 **Door Open / Ajar**
  - 💡 **Lights Left On** (Headlights / Hazards)
  - ⚠️ **Blocking Way / Gate / Parking**
  - 🪟 **Window Rolled Down**
  - 🚨 **Car Alarm Blaring**
  - 🛞 **Flat / Low Tyre Pressure**
  - 📦 **Item Left on Roof / Boot**
  - 🚫 **Wrong / No Parking Zone**
- **Instant Delivery**: Generates an official incident report reference (`SAF-YYYY-XXXX`) and notifies the vehicle owner on their mobile app in real-time.

### 2. 🔒 Locked Advanced Actions & Seamless Redirect
- If a guest wants to **write a custom text message** or **make a direct masked audio call**, these actions are gated with clear lock indicators.
- Clicking either button prompts the user to **Sign In** or **Create a Free Account** via an intuitive glassmorphic modal.

### 3. 👤 Full Registered User Mode (Sign In / Register)
- **Sign In**: Supports login with either:
  - Email (e.g., `kaif282907@gmail.com`)
  - Vehicle Registration Number (e.g., `MH01AB1234`)
- **Register**: Quick account creation (Citizen/Reporter, Vehicle Owner, Commercial Driver).
- **Unlocked Capabilities**:
  - 💬 **Custom Message Composer**: Type custom details up to 250 characters.
  - 📞 **Anonymous Masked Audio Call**: Initiates a masked relay call via `/api/v1/calls` with live in-browser call timer and status.
  - 💬 **Live Chat Stream**: Real-time message thread with the vehicle owner (auto-updates every 3.5 seconds).

### 4. 🎨 Premium Glassmorphic UI & Architecture
- **Dual Themes**: Smooth Dark Mode & Light Mode switcher.
- **Responsive Design**: Optimized for smartphones (360px+), tablets, and desktop displays.
- **Pure Web Standards**: Zero external npm dependencies. Fast load times anywhere.
- **Backend Switcher**: Built-in settings modal to toggle between Cloud Render backend (`https://safar-app-p17n.onrender.com`) and Local backend (`http://127.0.0.1:8787`).

---

## 🚀 How to Run Locally

### Option 1: Direct File Open
Simply double-click `index.html` in any modern web browser (Google Chrome, Edge, Safari, Firefox).

### Option 2: Local HTTP Server (Recommended)
Open PowerShell or Terminal in this folder and run:
```powershell
python -m http.server 8080
```
Then visit: [http://localhost:8080](http://localhost:8080)

---

## 🌐 Free Deployment Options

Because this is a pure static web app (HTML/CSS/JS), it can be hosted **100% free** on any static hosting provider without credit card requirements:

1. **Firebase Hosting (Free Spark Plan)**:
   ```bash
   firebase login
   firebase init hosting
   firebase deploy --only hosting
   ```
2. **GitHub Pages (Free)**:
   - Push this folder to a GitHub repository branch (e.g. `gh-pages` or `/docs`).
   - Enable GitHub Pages in Repository Settings -> Pages.
3. **Render Static Site (Free)**:
   - Create a new "Static Site" on Render pointing to your repository.
4. **Vercel or Netlify (Free)**:
   - Drag & drop this folder or connect your GitHub repository for instant global CDN deployment.

---

## 🔗 Architecture & Database Integration

```mermaid
flowchart TD
    User["Web Visitor / Citizen"] -->|Open Browser| Web["SAFAR Web (HTML/CSS/JS)"]
    Web -->|1. Vehicle Lookup| Backend["Python Flask Backend (Render)"]
    Backend -->|Query DB| DB[("TiDB Cloud MySQL")]
    Web -->|2. Quick Alert (No Login)| Backend
    Web -->|3. Custom Msg & Call (After Login)| Backend
    Backend -->|Push Notification & Sync| FlutterApp["SAFAR Mobile App (Vehicle Owner)"]
```

- **Render Backend**: `https://safar-app-p17n.onrender.com`
- **Database**: TiDB Cloud (`safar` database)
- **Flutter App Status**: Continues normal operation with zero changes required.
