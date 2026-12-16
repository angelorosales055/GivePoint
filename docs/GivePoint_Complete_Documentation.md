# GivePoint — Complete Project Documentation

<div align="center">

![University of Mindanao Seal](diagrams/um_logo.png)

**In Partial Project Requirement of**  
**APPLICATIONS DEV'T AND EMERGING TECHNOLOGIES**  
**CCE 106/L(3447)**

**GivePoint**

**Submitted by:**  
Angelo Rosales

**Submitted to:**  
Glenn Oliva

**December 2026**

</div>

---

# Chapter 1: Conceptualizing the Mobile Application

## I. Introduction

GivePoint is a role-based mobile application designed to help individuals in Davao City locate verified donation centers, inspect accepted item requirements, and coordinate physical drop-offs with charitable organizations. It integrates an interactive multi-layer OpenStreetMap directory with GPS and barangay area detection, item category and distance filters, real-time operating status, in-app live road routing, and direct donor–organization messaging with structured Donation Offer cards.

The application addresses common community-giving barriers such as scattered charity announcements across social media, unclear item acceptance guidelines, limited online visibility for grassroots organizations, and unverified listings. By bringing Donors, Charity Organization Representatives, and Administrators into a single centralized platform backed by proof-of-legitimacy verification, GivePoint makes local giving more transparent, reliable, and convenient.

To sustain cloud infrastructure, mapping, and verification operations while keeping core donation discovery and basic verified charity listings free, GivePoint incorporates a mission-aligned monetization model. Free accounts are supported by light, non-intrusive local advertisements, while charitable organizations can upgrade to **Partner Plus (₱499/month)** or **Organization Pro (₱999/month)** to remove ads completely and unlock priority urgent-need promotion and expanded organization tools processed via **PayMongo Checkout** (GCash, Maya, GrabPay, and cards) with automated Supabase webhook activation. In addition, GivePoint earns supplementary support through an optional **"Support GivePoint" voluntary GCash tip (₱20, ₱50, or ₱100)** for donors and **local Davao courier referral links** (such as Maxim, Lalamove, or local riders) for transporting heavy donation boxes.

---

## II. Purpose and Value Proposition

GivePoint is designed to simplify how donors discover legitimate donation centers in Davao City while giving charitable organizations an accessible platform to communicate real-time needs and coordinate drop-offs. The following problems and solutions explain how GivePoint's core features address common gaps in local charitable giving.

### Problems and Solutions

1. **Scattered and unverified donation center information:** Individuals with usable clothes, food, books, medical supplies, or pet goods often struggle to locate legitimate drop-off centers and risk wasted trips when requirements or schedules are outdated.  
   **Solution:** GivePoint provides an administrator-verified interactive Davao City map with GPS and manual barangay search, accepted-item and distance radius filters, live Open/Closed status, and Urgent need tags.
2. **Poor coordination and limited visibility for grassroots charities:** Smaller charitable groups and barangay relief desks often lack dedicated websites, making it hard to broadcast urgent shortages or confirm incoming donor drop-offs.  
   **Solution:** Charity Organization Representatives can submit centers through a two-step wizard, highlight urgent needs, confirm drop-offs via in-app chat and Donation Offer cards, and optionally boost visibility with ad-free Partner Plus or Organization Pro plans.
3. **Loss of public trust from outdated or illegitimate listings:** Unmoderated directories can expose donors to closed venues, duplicate entries, or unverified organizations, reducing long-term community participation.  
   **Solution:** GivePoint enforces proof-of-legitimacy uploads, automated completeness and duplicate checks, administrator approval with mandatory written rejection reasons, listing moderation, and user account governance.

---

## III. Target Audience

GivePoint is intended for community members, charitable groups, and platform moderators in Davao City who want a reliable, organized way to connect surplus goods with legitimate local causes. Its role-based interfaces support three primary user groups:

- **Donors:** Individuals, students, families, and local groups looking for nearby verified donation centers, item acceptance guidelines, directions, direct chat coordination, and saved drop-off locations.
- **Charity Organization Representatives:** Non-profit staff, barangay relief coordinators, shelters, and community outreach leaders who need to register donation centers, submit proof of legitimacy, post urgent item needs, manage schedules, and confirm donor drop-off offers.
- **Platform Administrators:** Designated moderators who verify organization submissions and supporting documents, approve or reject center registrations, audit active listings, and manage registered user accounts.

Overall, GivePoint bridges donors and charitable organizations inside one unified mobile platform. Features such as automatic Davao City GPS fallback, real-time messaging, optional ad-free organization tiers, and role-enforced access control make it practical for everyday community giving and disaster-response drives alike.

---

## IV. Core Functionalities

### 1. Donation Center Discovery, Mapping, and Coordination
Uses GPS detection with manual Davao City barangay fallback to display approved, active donation centers on a multi-layer OpenStreetMap (Street, Satellite, and Dark modes) with marker clustering. Donors can search by keyword, filter by accepted item categories and distance radius (up to 50 km), check live Philippine-time Open/Closed status and Urgent need indicators, view in-app road routes or external turn-by-turn directions, bookmark saved centers, and coordinate drop-offs via direct chat and structured Donation Offer cards.

### 2. Organization Center Registration and Management
Provides Charity Organization Representatives with a guided two-step registration wizard to submit center details, geocoded addresses with interactive map-pin adjustment, validated Philippine contact numbers, operating schedules, accepted item categories, urgent-need highlights, and proof-of-legitimacy documents (PDF, JPG, or PNG up to 5 MB). Representatives can track Pending, Approved, Rejected, or Inactive status, edit or resubmit rejected entries, pause active centers with confirmation, and respond to incoming donor offers and status alerts.

### 3. Administrative Verification and Platform Governance
Equips Administrators with a centralized dashboard and review queue to inspect pending submissions, view uploaded proof documents full-screen, run automated completeness, contact, schedule, and duplicate checks, and either publish approved centers immediately or reject them with a required written reason. Administrators can also edit or permanently remove outdated listings and search, suspend, reactivate, or delete user accounts while protecting the signed-in admin account from self-modification.

---

## V. Technical Feasibility & Flutter Elements

GivePoint is technically feasible because Flutter and Dart support cross-platform mobile deployment from a single codebase, while Supabase and open mapping services provide dependable cloud authentication, geospatial filtering, document storage, and real-time messaging without prohibitive API costs.

| Area | Technology or approach | Purpose |
|---|---|---|
| Cross-platform development | Flutter and Dart | Build one unified mobile application for Android, iOS, and web across all three user roles. |
| Interface, routing, and state | Flutter Material 3 widgets, GoRouter, and Provider | Render responsive Light/Dark screens, enforce role-based route guards, and manage app state cleanly. |
| Authentication, API, and database | Supabase Auth (Email OTP & Google OAuth), Edge Functions REST API, PostgreSQL with RLS, and Supabase Storage | Handle user sign-up/sign-in, role permissions, automated center validation, chat/offers, and secure proof/avatar storage. |
| Interactive mapping and routing | `flutter_map` (OpenStreetMap), `geolocator`, `geocoding`, OSRM routing, and `url_launcher` | Display multi-layer Davao City maps with clustering, GPS/manual barangay fallback, live road routes, and external directions or phone dialing. |
| Uploads, security, and alerts | `file_picker`, `flutter_secure_storage`, and native Android MethodChannel notifications | Upload PDF/JPG/PNG legitimacy proofs, persist encrypted session tokens, and deliver native Android banner notifications. |
| Monetization and sustainability | PayMongo Checkout (GCash, Maya, GrabPay, Cards) via Supabase webhooks, non-intrusive ads, and local courier referrals | Power ad-free Partner Plus (₱499/mo) and Organization Pro (₱999/mo) tiers, voluntary ₱20/₱50/₱100 GCash tips, and Davao courier referrals. |

---

# Chapter 2

## VI. Wireframes

![Sign In / Authentication Screen](screenshots/framed/02_sign_in.png)  
*Figure 1 Sign In / Authentication Screen* — Unified login entry point with email/password, visibility toggle, Continue with Google, Terms & Conditions, and automatic role-based routing.

![Donor Explore Map Dashboard](screenshots/framed/04_donor_explore.png)  
*Figure 2 Donor Explore Map Dashboard* — Active Davao City location header, keyword search bar, Filter button, multi-layer OpenStreetMap, draggable Nearby centers sheet, and four-tab bottom navigation bar.

![Filter Centers Screen](screenshots/framed/05_donor_filter.png)  
*Figure 3 Filter Centers Screen* — Multi-select accepted item chips, distance radius slider, validation for at least one selected item type, Apply filters, and Reset filters.

![Center Details Screen](screenshots/framed/06_center_details.png)  
*Figure 4 Center Details Screen (Donor Main Transaction)* — Map preview, live Open now / Closed status, address, schedule, tappable phone and email, Urgent item chips, Guidelines, routing, messaging, and saving.

![Direct Messaging & Donation Offer Screen](screenshots/framed/08_chat_offer.png)  
*Figure 5 Direct Messaging & Donation Offer Screen* — Real-time donor–organization messaging with structured Donation Offer cards and Confirmed/Received/Declined status tracking.

![Organization Manage Centers Dashboard](screenshots/framed/10_org_dashboard.png)  
*Figure 6 Organization Manage Centers Dashboard* — Register a center CTA, color-coded center status cards (Approved, Pending, Rejected, Inactive), inline Edit/Deactivate controls, and five-tab navigation bar.

![Register a Center Step 2](screenshots/framed/12_org_register_step2.png)  
*Figure 7 Register a Center Screen — Step 2 (Organization Main Transaction)* — Operating schedule, accepted items, Urgent need toggles, needs note, Proof of legitimacy upload, and Submit for review.

![Review Registration Screen](screenshots/framed/14_admin_review.png)  
*Figure 8 Review Registration Screen (Administrator Main Transaction)* — Submitted center metadata, full-screen proof document viewer, automated Information checked verification card, and Approve/Reject controls.

![Administrator Manage Users Screen](screenshots/framed/15_admin_users.png)  
*Figure 9 Administrator Manage Users Screen* — Account search, role filtering, Suspend/Reactivate/Delete actions, and Protected signed-in admin self-lockout prevention.

---

## VII. Task Analysis

### 1. Donor Main Transaction Process : Authenticating, Locating a Verified Center, and Completing a Drop-Off
**User Goal:** Create or sign in to a donor account, find a verified nearby donation center in Davao City that accepts the intended items, coordinate drop-off details, and navigate to complete the donation.
1. **Access & Authenticate (Welcome / Create Account / Sign In Screen):** Sign in with email/password or Google, or create a Donor account with Terms acceptance and 6-digit email OTP verification → routes to Donor Explore.
2. **Establish Location & Explore Map (Donor Explore Dashboard):** Grant GPS or pick a Davao City barangay manually → loads approved, active centers sorted by distance on OpenStreetMap.
3. **Search & Filter by Accepted Items and Distance (Filter Centers Screen):** Search keywords or filter item categories and distance radius → validates selection and refreshes map pins and list (with smart radius widening if empty).
4. **Inspect Center Details & Urgent Needs (Center Details Screen):** Review live Open/Closed status, address, hours, phone/email, Urgent tags, and Guidelines.
5. **Coordinate Drop-Off via Chat & Donation Offer (Chat Screen):** Send a text message or structured Donation Offer card and optionally save the center → organization confirms drop-off schedule.
6. **Navigate & Complete the Donation Drop-Off (Live Route / External Directions):** Follow live road route or external maps (or optional Davao courier referral), hand over items, and optionally leave a voluntary Support GivePoint GCash tip → organization marks offer Received.

### 2. Organization Main Transaction Process : Authenticating and Registering a Donation Center
**User Goal:** Authenticate as a Charity Organization Representative, register a new donation center with accurate Davao City location and proof of legitimacy, and manage its live status and donor offers.
1. **Access & Authenticate (Sign In / Create Account Screen):** Register under Organization role (OTP or Google) or sign in → routes to Manage Centers.
2. **Start Center Registration (Manage Centers Dashboard):** Tap `+ Register a center` → opens Step 1.
3. **Enter Center Details & Adjust Map Pin (Register Step 1):** Complete identity, Davao address, validated PH contact number, and map pin placement.
4. **Configure Schedule, Urgent Needs & Proof Upload (Register Step 2):** Set operating schedule, accepted/urgent items, attach PDF/JPG/PNG proof (≤ 5 MB), and submit → Edge Functions validate fields/duplicates and store Pending submission.
5. **Track Approval Status & Manage Ongoing Operations:** Monitor Registration status and Updates notifications (resubmitting if rejected or upgrading to ad-free Partner Plus / Organization Pro via PayMongo) and confirm incoming donor offers.

### 3. Administrator Main Transaction Process : Reviewing and Approving or Rejecting Center Registrations
**User Goal:** Audit pending donation center applications, inspect proof of legitimacy and automated verification checks, and publish legitimate centers or reject incomplete entries with clear feedback.
1. **Access & Authenticate (Sign In → Admin Overview):** Sign in with authorized admin credentials → loads live overview counts.
2. **Open Pending Registration Queue (Reviews Tab):** Filter Pending applications and open a submission.
3. **Inspect Proof Document & Automated Checks (Review Registration Screen):** View full proof document and run Recheck information.
4. **Approve or Reject Registration with Reason:** Approve to publish immediately or reject with a mandatory written reason; notifications dispatch and decision buttons lock.

### 4. Administrator User Account Management Process : Managing Registered User Accounts and Access Status
**User Goal:** Search, filter, and moderate registered Donor and Charity Organization accounts responsibly while preventing accidental administrator lockout.
1. **Open User Management Module (Admin Overview → Users Tab):** View total accounts and Active/Suspended badges.
2. **Search and Filter Registered Users:** Filter by name, email, or role (`All roles`, `Donor`, `Organization`).
3. **Suspend, Reactivate, or Delete a User Account:** Toggle access or confirm permanent deletion (Cancel aborts with `"Action cancelled."`).
4. **Enforce Administrator Self-Protection:** Signed-in admin account stays marked `Protected` and unmodifiable on both UI and backend.

---

## VIII. Use Case

![GivePoint Use Case Diagram](diagrams/use_case_diagram.png)  
*Figure 10 GivePoint Use Case Diagram*

This use case diagram illustrates how GivePoint's three primary actors—Donor, Charity Organization Representative, and Administrator—interact with the application across authentication, donation center discovery, messaging and offers, two-step registration with proof upload, optional PayMongo ad-free subscriptions, and administrative moderation.

---

## IX. Conceptual Framework

![GivePoint Conceptual Framework (IPO Model)](diagrams/conceptual_framework_v2.png)  
*Figure 11 GivePoint Conceptual Framework (IPO Model)*

---

## X. Gantt Chart

![GivePoint Development Gantt Chart](diagrams/gantt_chart_v2.png)  
*Figure 12 GivePoint Development Gantt Chart*

---

## XI. Test Case

| Case ID | Scenario | Precondition/Steps | Expected results | Actual results | Status |
|---|---|---|---|---|---|
| TC-01 | Register new donor account with validation | Open Create account, select Donor, enter valid name, unique email, 8+ char password, accept Terms, and verify OTP. | Donor account is created, token is saved securely, and user lands on Donor Explore. | Account created and routed to Explore screen. | Pass |
| TC-02 | Block duplicate email & admin self-signup | Sign up with an existing email; inspect role choices and test API request with role set to admin. | Duplicate email shows exact error; only Donor/Organization appear and admin signup is blocked. | Duplicate rejected; admin signup blocked. | Pass |
| TC-03 | Block suspended account sign-in | Open Sign in, enter credentials of a suspended account (Jose Cruz), and tap Sign in. | Sign-in is denied and displays "Incorrect email or password." | Suspended login denied with uniform error. | Pass |
| TC-04 | Enforce role routing & API permissions | Sign in as Donor, Organization, and Admin; send unauthorized admin/org API calls using Donor token. | Each role opens its assigned dashboard; unauthorized cross-role API calls return HTTP 403. | Correct dashboards loaded; API returned 403. | Pass |
| TC-05 | GPS unavailable fallback to manual area | Sign in as Donor with GPS denied, open Choose your area, pick a Davao barangay, and tap Find centers. | Exact fallback prompt appears and nearby verified centers load sorted by distance. | Fallback shown and Davao centers loaded. | Pass |
| TC-06 | Empty item filter & category filtering | Open Filter centers, tap Apply with zero items; then select Food and tap Apply filters. | Empty filter shows "Please select at least one item type."; Food filter updates pins and list. | Validation shown; Food filter worked cleanly. | Pass |
| TC-07 | Handle no matching centers found | Search a non-matching keyword until zero centers appear, then tap Widen or Clear filters. | Displays "No centers found. Try widening your search." and recovery buttons restore listings. | Empty state shown; recovery restored list. | Pass |
| TC-08 | Inspect center details, route & actions | Select an approved center, inspect Open now badge, and tap Get directions, Call, and Save center. | Full details, Urgent badges, and Guidelines appear; directions, dialer, and save sync work. | Details verified; route, call, and save passed. | Pass |
| TC-09 | Chat & Donation Offer coordination | Tap Message center, send a text message and structured Donation Offer card, then confirm as Org. | Messages and Donation Offer card sync in both threads with live Confirmed status. | Chat and offer synced with Confirmed badge. | Pass |
| TC-10 | Submit new center in 2 steps with proof | As Organization, tap + Register a center, complete Step 1 info/pin and Step 2 schedule/items/proof, then submit. | Center saves with Pending status and remains hidden from donors until admin approval. | Center submitted as Pending with proof. | Pass |
| TC-11 | Validate invalid phone, hours & proof | Test invalid PH phone, closing time <= opening time, empty categories, and missing proof file. | Inline validation blocks submission and displays exact error messages for each invalid field. | All invalid inputs blocked with exact errors. | Pass |
| TC-12 | Deactivate center with confirmation | Tap Deactivate on an approved center, tap Keep center active first, then confirm Deactivate center. | Cancel shows "Action cancelled." and keeps Active; confirm marks center Inactive. | Cancel aborted safely; confirm set Inactive. | Pass |
| TC-13 | Admin inspect proof, reject check & approve | Open a Pending registration, inspect proof, test blank rejection reason, then approve registration. | Blank reason shows "Please enter a reason for rejection."; approval publishes center live. | Blank reason blocked; approval published live. | Pass |
| TC-14 | Admin edit & remove listing confirmation | Open Listings tab, edit center details, then test Remove by canceling first and confirming second. | Edits persist; cancel shows "Action cancelled."; confirm removes listing from donor map. | Listing edited; cancel kept & confirm removed. | Pass |
| TC-15 | Admin manage users & self-protection | Open Users tab, filter by role, suspend/reactivate a donor, and inspect the signed-in admin card. | Target user toggles Suspended/Active; signed-in admin stays Protected and unmodifiable. | User status updated; own admin Protected. | Pass |

---

# Chapter 3: Demonstrating the Mobile Application

## XII. User Interface Manual

### Sign in or create an account
1. Open GivePoint and review the Welcome screen. Tap **Create an account** if you are a new user, or tap **I already have an account** to return to your existing workspace.
2. On the Create account screen, choose whether you are joining as a **Donor** or an **Organization** (administrator accounts are pre-assigned and cannot self-register).
3. Enter your full name, email address, and an 8-character password, check **I agree to the Terms & Conditions**, and tap **Create account**. Enter the 6-digit verification code sent to your inbox to activate your account.
4. Returning users can sign in with email and password or tap **Continue with Google**. After sign-in, GivePoint automatically opens your role-specific dashboard.

![Sign in or create an account steps](screenshots/strips/strip_01_auth.png)

### Navigate the main screens
Use the bottom navigation bar to move between core screens. GivePoint adapts the available tabs automatically based on your signed-in role:

| Role & Tab | What the user can do? |
|---|---|
| **Donor — Explore** | Detect GPS or pick a Davao City barangay, search and filter verified centers on OpenStreetMap, view live routes, and open center details. |
| **Donor — Messages** | Chat directly with charity organizations, send structured Donation Offer cards, and track Confirmed or Received status updates. |
| **Donor — Saved** | View bookmarked donation centers sorted by distance, open details, launch live routing, or remove saved centers. |
| **Organization — Centers** | Register new donation centers, monitor Pending/Approved/Rejected/Inactive badges, edit details, or deactivate active listings. |
| **Organization — Map & Updates** | View live donation center pins across Davao City and read chronological approval, rejection, message, and offer notifications. |
| **Admin — Overview & Reviews** | Monitor pending review, listing, and user totals; inspect uploaded proofs; and approve or reject center registrations. |
| **Admin — Listings, Users & Map** | Edit or remove listings, search and suspend/reactivate/delete user accounts, and inspect all Davao City pins visually. |
| **Account (Donor & Org)** | Switch between Light and Dark mode, edit display name, avatar photo, or password, read Terms & Conditions, and sign out safely. |

![Navigate main screens](screenshots/strips/strip_02_navigation.png)

### Find, filter, and inspect a donation center
1. Open the **Explore** tab to view verified Davao City donation centers near your GPS position. If GPS is off, tap the location header (**Choose your area**) to pick a Davao City barangay manually.
2. Type a center name or barangay in the search bar, or tap the green **Filter** button on the right to narrow results by item type and distance.
3. In **Find the right fit**, select one or more accepted item chips (such as **Clothes**, **Food**, or **Medical supplies**), drag the **Distance** slider, and tap **Apply filters**. Use **Reset filters** or one-tap radius widening whenever you want broader results.
4. Tap any map marker or card in **Nearby centers** to open **Center details**. Check the live **Open now / Closed** badge, **Urgent** item tags, and **Guidelines**, then tap **Show live route on map** or **Get directions** to travel to the drop-off location.

![Find, filter, and inspect a donation center](screenshots/strips/strip_03_donor_discover.png)

### Message centers, send Donation Offers, and save favorites
1. From **Center details**, tap the accepted item chips you plan to bring and tap **Message center**, or open an existing thread directly from the **Messages** tab.
2. Type a question in the chat box or tap **Offer** in the top-right corner to build a structured **Donation Offer** card listing your items, preferred drop-off schedule, and quantity note.
3. Watch the offer card's live status badge update as the charity representative marks your drop-off **Confirmed**, **Received**, or **Declined**. Unread replies show badge counts on the **Messages** tab.
4. To revisit trusted centers quickly, tap **Save center** (or the heart icon on any card). Open the **Saved** tab anytime to view your distance-sorted favorites, launch a route, or remove a saved center.

![Message centers and saved favorites](screenshots/strips/strip_04_donor_chat_saved.png)

### Register and manage a donation center (Organization)
1. Sign in as a Charity Organization Representative, open the **Centers** tab, and tap **+ Register a center** to launch the two-step wizard.
2. In **Step 1 (Center information)**, fill in the center name, organization name, street address, barangay, city, and Philippine contact number. Tap **Match address** or **Adjust pin** to position the map marker accurately, then tap **Continue to items & proof**.
3. In **Step 2 (Items & documents)**, set operating days and opening/closing hours, choose accepted item categories, mark any **Urgently needed** items, attach your **Proof of legitimacy** (PDF, JPG, or PNG up to 5 MB), and tap **Submit for review**.
4. Track verification progress in **Centers** and **Updates**. If rejected, open the center to read the reason and tap **Update & resubmit**. For approved centers, tap **Edit information** to update details or **Deactivate** to pause visibility with confirmation.

![Register and manage a donation center](screenshots/strips/strip_05_org_register.png)

### Verify registrations, manage users, and adjust settings
- **Review pending registrations (Admin):** Open the **Reviews** tab, filter by **Pending**, and select a center submission. Tap **Open full document** to inspect the uploaded proof, check **Information checked** (or tap **Recheck information**), then tap **Approve registration** to publish live or **Reject with a reason** to return feedback.
- **Moderate listings and user accounts (Admin):** Open **Listings** to edit or confirm removal of invalid centers. Open **Users** to search by name or email, filter by role, and tap **Suspend**, **Reactivate**, or **Delete** (with confirmation). Your own administrator account remains marked **Protected**.
- **Customize appearance, profile, and alerts (Account):** Open **Account** to switch between **Light mode** and **Dark mode** (including a dark map layer), tap **Edit profile & password** to update your display name, avatar, or password, read **Terms & Conditions**, or **Sign out**. On Android, native local notifications alert you to new messages, offers, and approval decisions.

![Verify registrations, manage users, and adjust settings](screenshots/strips/strip_06_admin_account.png)

---

## XIII. Feature Highlights

| Feature | How it addresses a user need |
|---|---|
| Role-based multi-user access & secure auth | Adapts screens and server-enforced permissions for Donors, Charity Organizations, and Administrators inside one app, supported by 6-digit email OTP verification, Google Sign-In, and blocked admin self-registration. |
| Multi-layer Davao map & GPS area fallback | Displays verified centers on OpenStreetMap with Street, Satellite, and Dark layers plus clustering. When GPS is unavailable, manual Davao City barangay selection prevents dead ends on any device. |
| Item & distance filtering with smart widening | Filters centers by accepted item categories and radius (up to 50 km), offering one-tap radius expansion when no nearby centers match so donors avoid wasted drop-off trips. |
| Live operating status, urgent needs & guidelines | Computes real-time Open/Closed status in Philippine time, highlights urgent item shortages and custom notes, and provides Donation Guidelines so donors bring properly prepared goods at the right time. |
| In-app live routing & external directions | Draws an OSRM road route polyline directly inside the app and launches external turn-by-turn navigation or the device phone dialer for seamless drop-off travel. |
| Direct messaging & Donation Offer cards | Connects donors and charity representatives in real-time chat with structured Donation Offer cards (items, schedule, notes) and Confirmed/Received/Declined tracking. |
| Two-step center registration & proof upload | Guides organizations through geocoded address entry, interactive map pinning, schedule validation, urgent-need tagging, and private PDF/JPG/PNG proof uploads. |
| Automated checks & admin governance | Supports full-screen proof review, automated duplicate/schedule checks, mandatory rejection reasons with locked decisions, listing moderation, and user account management with own-admin protection. |
| In-app updates, local alerts & Light/Dark themes | Delivers chronological update feeds and native Android notification banners for messages, offers, and approval decisions, alongside Light/Dark themes and profile/avatar management. |
| Sustainable ad-free plans, tips & courier referrals | Keeps basic giving and charity listings free via light ads, while ad-free Partner Plus (₱499/mo) and Organization Pro (₱999/mo) plans via PayMongo Checkout, voluntary ₱20/₱50/₱100 GCash tips, and Davao courier referrals sustain platform operations. |
