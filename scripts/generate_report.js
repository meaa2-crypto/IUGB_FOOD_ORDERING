const {
  Document,
  Packer,
  Paragraph,
  TextRun,
  HeadingLevel,
  Table,
  TableRow,
  TableCell,
  WidthType,
  BorderStyle,
  AlignmentType,
  PageBreak,
  LevelFormat,
  convertInchesToTwip,
  ShadingType,
  UnderlineType,
} = require("docx");
const fs = require("fs");
const path = require("path");

// ─── Helpers ────────────────────────────────────────────────────────────────

function h1(text) {
  return new Paragraph({
    text,
    heading: HeadingLevel.HEADING_1,
    spacing: { before: 400, after: 200 },
  });
}

function h2(text) {
  return new Paragraph({
    text,
    heading: HeadingLevel.HEADING_2,
    spacing: { before: 320, after: 160 },
  });
}

function h3(text) {
  return new Paragraph({
    text,
    heading: HeadingLevel.HEADING_3,
    spacing: { before: 240, after: 120 },
  });
}

function h4(text) {
  return new Paragraph({
    text,
    heading: HeadingLevel.HEADING_4,
    spacing: { before: 180, after: 100 },
  });
}

function para(text, { bold = false, italic = false, size = 24, color = "000000", spacing = {} } = {}) {
  return new Paragraph({
    spacing: { after: 120, ...spacing },
    children: [
      new TextRun({ text, bold, italic, size, color, font: "Calibri" }),
    ],
    alignment: AlignmentType.JUSTIFIED,
  });
}

function bullet(text, level = 0) {
  return new Paragraph({
    text,
    bullet: { level },
    spacing: { after: 80 },
    style: "ListParagraph",
  });
}

function pageBreak() {
  return new Paragraph({ children: [new PageBreak()] });
}

function spacer(lines = 1) {
  return new Paragraph({ text: "", spacing: { after: 120 * lines } });
}

function boldPara(label, text) {
  return new Paragraph({
    spacing: { after: 100 },
    alignment: AlignmentType.JUSTIFIED,
    children: [
      new TextRun({ text: label, bold: true, size: 24, font: "Calibri" }),
      new TextRun({ text: ` ${text}`, size: 24, font: "Calibri" }),
    ],
  });
}

// ─── Table helpers ───────────────────────────────────────────────────────────

function makeTable(headers, rows, widths) {
  const borderStyle = {
    style: BorderStyle.SINGLE,
    size: 1,
    color: "AAAAAA",
  };
  const borders = {
    top: borderStyle,
    bottom: borderStyle,
    left: borderStyle,
    right: borderStyle,
    insideHorizontal: borderStyle,
    insideVertical: borderStyle,
  };

  const headerCells = headers.map((h, i) =>
    new TableCell({
      borders,
      shading: { fill: "1F4E79", type: ShadingType.CLEAR, color: "auto" },
      width: widths ? { size: widths[i], type: WidthType.PERCENTAGE } : undefined,
      children: [
        new Paragraph({
          alignment: AlignmentType.CENTER,
          children: [new TextRun({ text: h, bold: true, color: "FFFFFF", size: 22, font: "Calibri" })],
        }),
      ],
    })
  );

  const dataRows = rows.map((row, ri) =>
    new TableRow({
      children: row.map((cell, ci) =>
        new TableCell({
          borders,
          shading: {
            fill: ri % 2 === 0 ? "EBF3FB" : "FFFFFF",
            type: ShadingType.CLEAR,
            color: "auto",
          },
          width: widths ? { size: widths[ci], type: WidthType.PERCENTAGE } : undefined,
          children: [
            new Paragraph({
              alignment: AlignmentType.LEFT,
              children: [new TextRun({ text: cell, size: 22, font: "Calibri" })],
              spacing: { after: 60 },
            }),
          ],
        })
      ),
    })
  );

  return new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    rows: [
      new TableRow({ children: headerCells, tableHeader: true }),
      ...dataRows,
    ],
  });
}

function codeBlock(text) {
  return new Paragraph({
    spacing: { before: 40, after: 40 },
    shading: { fill: "F2F2F2", type: ShadingType.CLEAR, color: "auto" },
    children: [
      new TextRun({ text, font: "Courier New", size: 18, color: "002060" }),
    ],
  });
}

// Renders a multi-line ASCII diagram correctly in Word using Courier New (monospace)
// Each line becomes its own paragraph so alignment is preserved
function diagram(text) {
  const lines = text.split("\n");
  return lines.map((line, i) =>
    new Paragraph({
      spacing: {
        before: i === 0 ? 120 : 0,
        after: i === lines.length - 1 ? 120 : 0,
        line: 276,
      },
      shading: { fill: "1E1E2E", type: ShadingType.CLEAR, color: "auto" },
      children: [
        new TextRun({
          text: line === "" ? " " : line,
          font: "Courier New",
          size: 17,
          color: "D4D4D4",
        }),
      ],
    })
  );
}

// ─── UML Class Diagram helpers ───────────────────────────────────────────────
// Colors matching the academic purple/lavender UML style in the screenshot
const UML_HEADER_BG  = "5C6BC0";  // indigo 400 (class name background)
const UML_ATTR_BG    = "E8EAF6";  // indigo 50  (attributes background)
const UML_METHOD_BG  = "EDE7F6";  // deep purple 50 (methods background)
const UML_BORDER_COL = "7986CB";  // indigo 300  (border color)
const UML_TEXT_ATTR  = "1A237E";  // indigo 900  (attribute text)
const UML_TEXT_MTH   = "4A148C";  // deep purple 900 (method text)

function _umlBorder(color) {
  return { style: BorderStyle.SINGLE, size: 6, color };
}
function _umlBorders(color) {
  const b = _umlBorder(color);
  return { top: b, bottom: b, left: b, right: b, insideHorizontal: b, insideVertical: b };
}
function _noVisualBorder() {
  const b = { style: BorderStyle.NONE, size: 0, color: "FFFFFF" };
  return { top: b, bottom: b, left: b, right: b, insideHorizontal: b, insideVertical: b };
}

/**
 * Creates a UML class box (Word table) with header, attributes, and optional methods.
 * @param {string} className  Display name of the class
 * @param {string[]} attributes  e.g. ["+String userID [PK]", ...]
 * @param {string[]} methods     e.g. ["+login()", ...]
 */
function makeUmlBox(className, attributes, methods = []) {
  const borders  = _umlBorders(UML_BORDER_COL);
  const margins  = { top: 60, bottom: 60, left: 120, right: 120 };

  const headerRow = new TableRow({
    children: [new TableCell({
      shading: { fill: UML_HEADER_BG, type: ShadingType.CLEAR, color: "auto" },
      borders,
      margins,
      children: [
        new Paragraph({
          alignment: AlignmentType.CENTER,
          spacing: { before: 60, after: 60 },
          children: [new TextRun({
            text: className,
            font: "Calibri",
            size: 22,
            bold: true,
            color: "FFFFFF",
          })],
        }),
      ],
    })],
  });

  const attrRow = new TableRow({
    children: [new TableCell({
      shading: { fill: UML_ATTR_BG, type: ShadingType.CLEAR, color: "auto" },
      borders,
      margins,
      children: attributes.length > 0
        ? attributes.map(a => new Paragraph({
            spacing: { before: 30, after: 30 },
            children: [new TextRun({ text: a, font: "Calibri", size: 19, color: UML_TEXT_ATTR })],
          }))
        : [new Paragraph({ text: " ", spacing: { before: 40, after: 40 } })],
    })],
  });

  const rows = [headerRow, attrRow];

  if (methods.length > 0) {
    rows.push(new TableRow({
      children: [new TableCell({
        shading: { fill: UML_METHOD_BG, type: ShadingType.CLEAR, color: "auto" },
        borders,
        margins,
        children: methods.map(m => new Paragraph({
          spacing: { before: 30, after: 30 },
          children: [new TextRun({ text: m, font: "Calibri", size: 19, color: UML_TEXT_MTH, italics: true })],
        })),
      })],
    }));
  }

  return new Table({ rows, width: { size: 100, type: WidthType.PERCENTAGE } });
}

/**
 * Places multiple UML boxes side-by-side in an invisible outer table.
 * @param {Array<{box: Table, width: number}>} items  Each item has a box and a % width
 */
function umlSideBySide(items) {
  const nb = _noVisualBorder();
  return new Table({
    width: { size: 100, type: WidthType.PERCENTAGE },
    borders: nb,
    rows: [new TableRow({
      children: items.map(item => new TableCell({
        width: { size: item.width, type: WidthType.PERCENTAGE },
        borders: nb,
        verticalAlign: "top",
        margins: { left: 100, right: 100 },
        children: [item.box, new Paragraph({ text: "", spacing: { after: 0 } })],
      })),
    })],
  });
}

/**
 * Renders an academic-style UML relationship connector line.
 * e.g. umlRelLine("User", "1", "places", "*", "Order")
 */
function umlRelLine(from, card1, label, card2, to) {
  return new Paragraph({
    alignment: AlignmentType.CENTER,
    spacing: { before: 100, after: 100 },
    children: [
      new TextRun({ text: from, font: "Calibri", size: 20, bold: true, color: "3949AB" }),
      new TextRun({ text: `  [${card1}]`, font: "Calibri", size: 18, color: "7986CB" }),
      new TextRun({ text: `  ─── ${label} ───▶  `, font: "Calibri", size: 20, color: "5C6BC0" }),
      new TextRun({ text: `[${card2}]  `, font: "Calibri", size: 18, color: "7986CB" }),
      new TextRun({ text: to, font: "Calibri", size: 20, bold: true, color: "3949AB" }),
    ],
  });
}

// ─── Title page ─────────────────────────────────────────────────────────────

function titlePage() {
  return [
    spacer(4),
    new Paragraph({
      alignment: AlignmentType.CENTER,
      spacing: { after: 200 },
      children: [
        new TextRun({
          text: "IUGB ORDERING FOOD SERVICES",
          bold: true,
          size: 52,
          font: "Calibri",
          color: "1F4E79",
          allCaps: true,
        }),
      ],
    }),
    new Paragraph({
      alignment: AlignmentType.CENTER,
      spacing: { after: 200 },
      children: [
        new TextRun({
          text: "Technical and Functional Report",
          bold: true,
          size: 36,
          font: "Calibri",
          color: "2E75B6",
        }),
      ],
    }),
    new Paragraph({
      alignment: AlignmentType.CENTER,
      spacing: { after: 600 },
      children: [
        new TextRun({
          text: "Online Food Ordering & Management Application",
          bold: false,
          size: 28,
          font: "Calibri",
          color: "595959",
          italics: true,
        }),
      ],
    }),
    new Paragraph({
      alignment: AlignmentType.CENTER,
      spacing: { after: 120 },
      children: [
        new TextRun({ text: "Institut Universitaire du Golfe de Biscaye (IUGB)", size: 24, font: "Calibri", bold: true }),
      ],
    }),
    new Paragraph({
      alignment: AlignmentType.CENTER,
      spacing: { after: 120 },
      children: [
        new TextRun({ text: "Côte d'Ivoire", size: 24, font: "Calibri" }),
      ],
    }),
    spacer(2),
    new Paragraph({
      alignment: AlignmentType.CENTER,
      children: [
        new TextRun({ text: `Date: ${new Date().toLocaleDateString("en-GB", { year: "numeric", month: "long", day: "numeric" })}`, size: 22, font: "Calibri", color: "595959" }),
      ],
    }),
    pageBreak(),
  ];
}

// ─── Document assembly ───────────────────────────────────────────────────────

const children = [
  ...titlePage(),

  // ═══════════════════════════════════════════════════════════════════════════
  // 1. INTRODUCTION
  // ═══════════════════════════════════════════════════════════════════════════
  h1("1. Introduction"),
  h2("1.1 Purpose of the Report"),
  para(
    "This report provides a complete and structured description of the IUGB Ordering Food Services application – a digital system designed to manage food ordering and operations at the IUGB (Institut Universitaire du Golfe de Biscaye) campus cafeteria in Côte d'Ivoire."
  ),
  para(
    "The document is intended for both technical and non-technical stakeholders of the institution. It presents the motivations behind the project, formulates the problem being addressed, defines the objectives pursued, and details the technical solution adopted – including its software architecture, data design, and security mechanisms."
  ),
  para(
    "This report also serves as a reference document for any future evolution of the system or for its academic evaluation."
  ),
  spacer(),

  // ═══════════════════════════════════════════════════════════════════════════
  // 2. MOTIVATION
  // ═══════════════════════════════════════════════════════════════════════════
  pageBreak(),
  h1("2. Motivation"),
  para(
    "Campus catering is an essential service to university life. At IUGB, the cafeteria serves a large number of students, faculty, and administrative staff every day, all seeking to eat within a very limited time – between classes, during short breaks, or before lectures."
  ),
  para(
    "Prior to this project, the ordering process relied entirely on physical and manual interactions: the student walked to the cafeteria, consulted the on-site menu, waited in line, placed an oral order, paid in cash, and then waited for their meal to be prepared. This approach generated several problems observed on a daily basis:"
  ),
  bullet("Long queues during peak hours, especially between 12:00 PM and 2:00 PM."),
  bullet("Poor stock management for menu items, frequently leading to unexpected shortages."),
  bullet("Lack of visibility on available menus in advance, forcing students to commute without knowing if their desired dish was available."),
  bullet("Untraceable financial management, entirely cash-based, with no transaction history."),
  bullet("No delivery mechanism for students wishing to receive their order at a specific location on campus."),
  bullet("No planning data for the kitchen staff to anticipate daily production needs."),
  spacer(),
  para(
    "Faced with these limitations, the idea of a dedicated digital application for online food ordering emerged as a natural and relevant response, in line with the digital transformation wave experienced by many university campuses worldwide."
  ),
  spacer(),

  // ═══════════════════════════════════════════════════════════════════════════
  // 3. DETAILED DESCRIPTION OF THE PROBLEM
  // ═══════════════════════════════════════════════════════════════════════════
  pageBreak(),
  h1("3. Detailed Description of the Problem"),

  h2("3.1 Problem Description"),
  para(
    "The core problem can be summarized as follows: the absence of a digital food order management system at the IUGB cafeteria results in a degraded user experience for students, difficult operational management for staff, and an overall lack of visibility for the administration."
  ),
  para("The specific problems identified are:"),
  bullet("Congestion at service points: Without pre-ordering, all students arrive simultaneously at the same location, creating long and inefficient queues."),
  bullet("Unanticipated stock shortages: Staff have no proactive tool to manage available dish stocks based on real orders."),
  bullet("Lack of flexibility in payment methods: Cash-only payment is inconvenient, unhygienic, and provides no financial traceability."),
  bullet("No order tracking: Once an oral order is placed, the student has no way to track the preparation or delivery status of their meal."),
  bullet("Absence of meal planning: Kitchen staff cannot efficiently anticipate daily production due to a lack of predictable orders."),
  bullet("Opaque administrative management: Administration has no access to performance indicators (revenue, most ordered dishes, daily statistics)."),
  spacer(),

  h2("3.2 Scope and Objectives"),
  para(
    "The project scope covers the entire lifecycle of a food order in the university context of IUGB, from menu browsing to meal delivery or pick-up."
  ),
  h3("Primary Objectives"),
  makeTable(
    ["#", "Objective"],
    [
      ["O1", "Allow students to browse the daily menu and place orders remotely via a mobile application"],
      ["O2", "Implement a digital payment system via campus e-wallet and QR Code"],
      ["O3", "Provide administrative staff (admin, cashier) with a real-time order management dashboard"],
      ["O4", "Enable delivery agents to manage and track their assigned deliveries"],
      ["O5", "Implement menu item stock management with low-stock alerts"],
      ["O6", "Allow configuration of the weekly menu and order pick-up time slots"],
      ["O7", "Provide real-time push notifications to students about their order status changes"],
      ["O8", "Provide administration with global statistics (orders, revenue, users)"],
    ],
    [8, 92]
  ),
  spacer(),
  h3("Out of Scope"),
  bullet("Integration with third-party mobile payment providers (Orange Money, Wave) in production mode – a simulation is in place."),
  bullet("A dedicated student-facing web application (the web client is an admin portal only)."),
  bullet("Loyalty programs or promotional discount modules."),
  spacer(),

  h2("3.3 Target Audience"),
  para(
    "The application targets four distinct user profiles, each with specific needs:"
  ),
  makeTable(
    ["Profile", "Description", "Primary Access"],
    [
      ["Student", "Main application user. Browses the menu, places orders, makes QR payments, manages their campus wallet, and tracks deliveries.", "Flutter Mobile App"],
      ["Staff", "Cafeteria personnel who manage incoming orders, scan payment QR codes, and handle meal handover.", "Flutter Mobile App (admin view)"],
      ["Admin", "Platform manager: manages menus, items, delivery zones, time slots, statistics, and wallet top-ups.", "Flutter Mobile App (admin dashboard)"],
      ["Delivery Agent", "Agent responsible for delivering orders to campus locations. Views assigned missions and updates delivery status.", "Flutter Mobile App (delivery view)"],
    ],
    [12, 60, 28]
  ),
  spacer(),

  h2("3.4 Outcome"),
  para("Upon deployment of this application, the expected outcomes are:"),
  bullet("Reduced waiting time at the cafeteria through pre-ordering and scheduled time slots."),
  bullet("Better stock management through real-time order data, with low-stock alerts."),
  bullet("Full financial traceability through the e-wallet system and transaction history."),
  bullet("Improved user experience with real-time order tracking and push notifications."),
  bullet("Operational gains for staff: centralized dashboard, statistics, and data exports."),
  bullet("Secure transactions through cryptographically signed QR codes."),
  spacer(),

  // ═══════════════════════════════════════════════════════════════════════════
  // 4. ANALYSIS AND SOLUTION APPROACH
  // ═══════════════════════════════════════════════════════════════════════════
  pageBreak(),
  h1("4. Analysis and Solution Approach"),

  h2("4.1 Solution Approach"),
  para(
    "After problem analysis, a mobile-first, three-tier solution was adopted:"
  ),
  bullet("A Flutter mobile application (Android) allowing all user profiles to interact with the system."),
  bullet("A Node.js/Express REST API serving as the central business logic layer, connected to a MySQL database."),
  bullet("A MySQL database managed via the Sequelize ORM, ensuring referential integrity and data consistency."),
  spacer(),
  para("This architecture was chosen for the following reasons:"),
  bullet("Flutter enables targeting Android with a single codebase, suited to the IUGB students' device ecosystem."),
  bullet("Node.js + Express offers rapid development, non-blocking I/O handling, and a rich NPM ecosystem."),
  bullet("Sequelize ORM abstracts the database layer, facilitates migrations, and guarantees relationship integrity."),
  bullet("Socket.IO enables real-time communication between the backend and clients, essential for order updates."),
  bullet("Firebase Cloud Messaging (FCM) ensures reliable push notification delivery even when the app is in the background."),
  spacer(),

  h2("4.2 Functional Requirements"),

  h3("Authentication Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-AUTH-01", "A user must be able to create an account with name, email, and password"],
      ["F-AUTH-02", "A user must be able to log in and receive a JWT access token and a refresh token"],
      ["F-AUTH-03", "The system must support access token renewal via the refresh token"],
      ["F-AUTH-04", "A user must be able to log out, revoking their refresh token"],
      ["F-AUTH-05", "The system must apply rate limiting on authentication endpoints to prevent brute-force attacks (e.g., 10 attempts / 60 seconds per IP)"],
    ],
    [12, 88]
  ),
  spacer(),

  h3("Menu Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-MENU-01", "Any authenticated user must be able to browse the daily menu (filtered by weekday)"],
      ["F-MENU-02", "The administrator must be able to create, update, and archive menu items"],
      ["F-MENU-03", "The system must manage the stock of each item and automatically decrement it upon order placement"],
      ["F-MENU-04", "The administrator must be able to configure the weekly menu (assign items to each day of the week)"],
      ["F-MENU-05", "The system must alert on low-stock items (configurable threshold)"],
    ],
    [12, 88]
  ),
  spacer(),

  h3("Orders Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-ORD-01", "A student must be able to compose a cart and place an order with a delivery mode and time slot"],
      ["F-ORD-02", "Order creation must be transactional (stock, tickets, and order record created atomically)"],
      ["F-ORD-03", "Each student has a ticket balance limiting the number of orders they can place"],
      ["F-ORD-04", "A student must be able to view their order history and order details"],
      ["F-ORD-05", "Admin/staff must be able to list, filter, and update order statuses"],
      ["F-ORD-06", "The system must send a push notification to the student upon any order status change"],
    ],
    [12, 88]
  ),
  spacer(),

  h3("Payment & Wallet Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-PAY-01", "Each student has a campus wallet with a rechargeable balance"],
      ["F-PAY-02", "The administrator must be able to top up a student's wallet (by email or user ID)"],
      ["F-PAY-03", "A student must be able to view their balance and full transaction history"],
      ["F-PAY-04", "QR Code payment must allow staff to securely debit the student's wallet"],
      ["F-PAY-05", "A QR token must expire after 3 minutes and be signed cryptographically (HMAC-SHA256)"],
      ["F-PAY-06", "Wallet debit must be atomic and protected against double charges"],
    ],
    [12, 88]
  ),
  spacer(),

  h3("Delivery Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-DEL-01", "The admin must be able to assign a delivery to a delivery agent"],
      ["F-DEL-02", "The delivery agent must be able to view their assigned missions and update delivery status"],
      ["F-DEL-03", "The system must support multiple delivery types: on-site consumption, counter pick-up, and delivery"],
    ],
    [12, 88]
  ),
  spacer(),

  h3("Administration Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-ADM-01", "The administrator must have access to a dashboard with key statistics (orders, revenue, active users, active menu items)"],
      ["F-ADM-02", "The system must allow export of order and payment data"],
      ["F-ADM-03", "The administrator must be able to manage delivery zones and types"],
      ["F-ADM-04", "The administrator must be able to configure available time slots"],
      ["F-ADM-05", "The administrator must be able to manage menu categories"],
    ],
    [12, 88]
  ),
  spacer(),

  h3("Reviews Module"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["F-REV-01", "A student must be able to rate and comment on a delivered order"],
      ["F-REV-02", "Reviews must be linked to a specific order and visible to the admin"],
    ],
    [12, 88]
  ),
  spacer(),

  h2("4.3 Data Requirements"),
  para("The system relies on the following data entities:"),
  makeTable(
    ["Entity", "Key Description"],
    [
      ["users", "User profile with role (student, admin, staff, delivery) and ticket balance"],
      ["menu", "Dish categories (e.g., Hot Meals, Beverages)"],
      ["menu_items", "Individual items with price, stock, image URL, and active/inactive status"],
      ["menu_item_options", "Item variants (e.g., size, topping) with price delta"],
      ["weekly_menu_items", "Item ↔ weekday association (1=Monday … 7=Sunday)"],
      ["time_slots", "Order pick-up or delivery time slots"],
      ["orders", "Orders with status, delivery type, total price, and time slot"],
      ["order_items", "Order line items (item, quantity, unit price)"],
      ["delivery_type", "Delivery types: DT-ONSITE, DT-PICKUP, DT-DELIVER"],
      ["deliveries", "Delivery missions assigned to a delivery agent"],
      ["payments", "Payments linked to an order with method and status"],
      ["payment_methods", "Available payment methods (wallet, mobile money)"],
      ["wallet", "Campus wallet account of a user with balance"],
      ["wallet_transactions", "Full history of all wallet debits and credits"],
      ["reviews", "Ratings and comments submitted by students on an order"],
      ["refresh_tokens", "JWT refresh tokens with expiry date and revocation support"],
      ["user_device_tokens", "FCM device tokens for push notifications"],
      ["settings", "Global application settings (key-value pairs)"],
    ],
    [22, 78]
  ),
  spacer(),
  h3("Critical Integrity Constraints"),
  bullet("All operations simultaneously touching stock, orders, and tickets (order creation) OR wallet balance and payments (QR payment) must execute within atomic MySQL transactions."),
  bullet("Deletions of menu items and delivery zones are logical deletions (isActive = false) to preserve the integrity of existing orders."),
  bullet("Refresh tokens are stored as SHA-256 hashes — never in plain text."),
  spacer(),

  h2("4.4 Security Requirements"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["S-01", "All protected routes must require a valid JWT Bearer token in the HTTP Authorization header"],
      ["S-02", "Passwords must be hashed with bcrypt (cost factor 10) before storage"],
      ["S-03", "Refresh tokens must be stored as SHA-256 hashes and individually revocable"],
      ["S-04", "QR payment tokens must be signed with HMAC-SHA256 using a server secret and expire after 3 minutes"],
      ["S-05", "QR signature comparison must use crypto.timingSafeEqual to prevent timing attacks"],
      ["S-06", "Authentication endpoints (/api/auth/login, /api/auth/register) must be subject to rate limiting"],
      ["S-07", "Role-Based Access Control (RBAC) must be enforced on each route"],
      ["S-08", "HTTP security headers must be configured via Helmet.js"],
      ["S-09", "Wallet debit must use a pessimistic database lock (FOR UPDATE) to prevent race conditions"],
      ["S-10", "All incoming data must be validated against a Zod schema before any processing"],
    ],
    [8, 92]
  ),
  spacer(),

  h2("4.5 Network Requirements"),
  makeTable(
    ["ID", "Requirement"],
    [
      ["N-01", "The backend must expose a REST API on port 5000 (configurable via .env)"],
      ["N-02", "The backend must expose a Socket.IO server on the same port for real-time updates"],
      ["N-03", "The CORS policy must be configurable via the CORS_ORIGINS environment variable to distinguish between development and production environments"],
      ["N-04", "Uploaded images (menu items) must be served statically via the /uploads path with appropriate CORS headers"],
      ["N-05", "The mobile app must reach the server via 10.0.2.2:5000 on the Android emulator and via LAN IP on a physical device"],
      ["N-06", "Push notifications must transit via Firebase Cloud Messaging (FCM) using the firebase-admin SDK"],
      ["N-07", "The API must expose a health check endpoint GET /health for availability monitoring"],
    ],
    [8, 92]
  ),
  spacer(),

  // ═══════════════════════════════════════════════════════════════════════════
  // 5. ARCHITECTURE AND OVERALL SOLUTION
  // ═══════════════════════════════════════════════════════════════════════════
  pageBreak(),
  h1("5. Architecture and Overall Solution"),

  h2("5.1 Architecture"),
  para(
    "The IUGB Ordering Food Services application follows a three-tier client-server architecture:"
  ),
  spacer(),
  ...diagram(
`+--------------------------------------------------+
|            TIER 1 — CLIENT LAYER                 |
|         Flutter Mobile Application               |
|  Dio HTTP  |  Provider  |  Socket.IO Client      |
|  Firebase Messaging  |  QR Scanner               |
+------------------------+-------------------------+
                         |
              HTTPS / WebSocket (WSS)
              REST API + Socket.IO events
                         |
+------------------------v-------------------------+
|            TIER 2 — API LAYER                    |
|         Node.js / Express v5 Backend             |
|  Routes  |  Controllers  |  Middlewares          |
|  JWT Auth  |  Zod  |  Helmet  |  Rate Limiter    |
|  Sequelize ORM  |  Socket.IO  |  Firebase Admin  |
|  Multer (uploads)  |  push.service.js            |
+------------------------+-------------------------+
                         |
               MySQL Protocol (TCP)
                         |
+------------------------v-------------------------+
|            TIER 3 — DATA LAYER                   |
|              MySQL Database                      |
|     19 tables  |  ACID Transactions              |
|     Referential Integrity (FK constraints)       |
+------------------------+-------------------------+
                         |
              Firebase Cloud Messaging
                         |
+------------------------v-------------------------+
|           EXTERNAL SERVICES                      |
|      Firebase Cloud Messaging (FCM)              |
|      Push notification delivery to devices       |
+--------------------------------------------------+`
  ),
  spacer(),

  h3("Tier 1 – Client Layer (Flutter Mobile Application)"),
  para(
    "The mobile application is built with Dart/Flutter, targeting Android. It communicates with the backend via the Dio HTTP client library. State management uses the Provider pattern. The Socket.IO Client library enables real-time event reception (new orders, status updates). Firebase Messaging receives FCM push notifications, and flutter_local_notifications displays them locally on the device."
  ),
  spacer(),

  h3("Tier 2 – API Layer (Node.js/Express Backend)"),
  para("The backend is built with Node.js and Express v5, following an MVC architecture:"),
  bullet("Routes: Define API endpoints and apply authentication and role middlewares."),
  bullet("Controllers: Contain business logic and orchestrate model access."),
  bullet("Models: Define Sequelize entities and their associations."),
  bullet("Middlewares: JWT authentication (auth.js), role control (roles.js), Zod validation (validate.js), rate limiting (rateLimit.js), and centralized error handling (errorHandler.js)."),
  bullet("Services: FCM push notification service (push.service.js)."),
  spacer(),

  h3("Tier 3 – Data Layer (MySQL / Sequelize ORM)"),
  para(
    "Sequelize is used as the ORM to define models, their associations, and to execute ACID transactions. The MySQL database is initialized via SQL scripts (schema.sql + seed.sql). A database backup script (PowerShell) is provided for Windows environments."
  ),
  spacer(),

  h3("Technology Stack Summary"),
  makeTable(
    ["Component", "Technology", "Version"],
    [
      ["Mobile Application", "Flutter / Dart", "SDK ^3.9.2"],
      ["Backend API", "Node.js + Express", "Express ^5.2.1"],
      ["ORM", "Sequelize", "^6.37.8"],
      ["Database", "MySQL", "8.x"],
      ["Input Validation", "Zod", "^4.1.5"],
      ["Authentication", "JWT (jsonwebtoken)", "^9.0.2"],
      ["Password Hashing", "bcryptjs", "^3.0.2"],
      ["Real-time", "Socket.IO", "^4.8.1"],
      ["Push Notifications", "Firebase Admin SDK", "^12.7.0"],
      ["File Upload", "Multer", "^2.1.1"],
      ["HTTP Security", "Helmet.js", "^8.1.0"],
      ["HTTP Client (mobile)", "Dio", "^5.9.2"],
      ["State Management", "Provider", "^6.1.5"],
      ["QR Code (mobile)", "qr_flutter + mobile_scanner", "^4.1.0 / ^5.2.3"],
      ["Local Notifications", "flutter_local_notifications", "^17.2.4"],
    ],
    [30, 40, 30]
  ),
  spacer(),

  h2("5.2 Functional Solution"),

  h3("Student Profile (role: student)"),
  bullet("Browse the daily menu, filtered by weekday"),
  bullet("Compose a cart and place orders (with delivery type and time slot selection)"),
  bullet("View campus wallet balance and transaction history"),
  bullet("Simulate Mobile Money wallet top-up"),
  bullet("Generate a secure QR payment code linked to a specific order"),
  bullet("Track order status in real time"),
  bullet("Rate and review a completed order"),
  bullet("View the weekly menu planning"),
  spacer(),

  h3("Admin Profile (role: admin)"),
  bullet("Dashboard with key statistics (total orders, revenue, registered users, active items, today's orders)"),
  bullet("Full menu item management (create, update, archive, manage stock)"),
  bullet("Weekly menu configuration (plan items by day)"),
  bullet("Delivery zone and type management"),
  bullet("Time slot management"),
  bullet("Student wallet top-up (by email or user ID)"),
  bullet("View all top-up transactions"),
  bullet("Scan and validate QR payment codes"),
  bullet("Order management (list, detail, status update)"),
  bullet("Assign deliveries to delivery agents"),
  bullet("Export data (orders, payments)"),
  spacer(),

  h3("Staff Profile (role: staff)"),
  bullet("View and manage incoming orders"),
  bullet("Scan and validate QR payment codes"),
  bullet("View top-up transactions"),
  spacer(),

  h3("Delivery Agent Profile (role: delivery)"),
  bullet("View assigned deliveries"),
  bullet("Update delivery status (in transit, delivered, etc.)"),
  spacer(),

  h2("5.2.1 Use Case Diagram"),
  para("The following table presents all use cases identified for the system, organized by category and actor:"),
  spacer(),
  makeTable(
    ["Use Case", "Actor(s)", "Module"],
    [
      ["UC01 – Register", "All users", "Authentication"],
      ["UC02 – Log In", "All users", "Authentication"],
      ["UC03 – Log Out", "All users", "Authentication"],
      ["UC04 – Refresh Token", "All users", "Authentication"],
      ["UC05 – Browse Daily Menu", "All authenticated users", "Menu"],
      ["UC06 – Browse Weekly Menu", "All authenticated users", "Menu"],
      ["UC07 – Create / Update / Archive Menu Item", "Admin", "Menu"],
      ["UC08 – Manage Item Stock", "Admin", "Menu"],
      ["UC09 – Configure Weekly Menu", "Admin", "Menu"],
      ["UC10 – Place an Order", "Student", "Orders"],
      ["UC11 – View My Orders", "Student", "Orders"],
      ["UC12 – Track Order Status", "Student", "Orders"],
      ["UC13 – List & Filter All Orders", "Admin / Staff", "Orders"],
      ["UC14 – Update Order Status", "Admin / Staff", "Orders"],
      ["UC15 – Receive Order Notification", "Student", "Orders"],
      ["UC16 – View Wallet Balance", "Student", "Payment"],
      ["UC17 – View Transaction History", "Student", "Payment"],
      ["UC18 – Generate QR Payment Code", "Student", "Payment"],
      ["UC19 – Scan QR & Charge Wallet", "Admin / Staff", "Payment"],
      ["UC20 – Top Up Student Wallet", "Admin", "Payment"],
      ["UC21 – Simulate Mobile Money Top-Up", "Student", "Payment"],
      ["UC22 – Assign Delivery to Agent", "Admin", "Delivery"],
      ["UC23 – View Assigned Deliveries", "Delivery Agent", "Delivery"],
      ["UC24 – Update Delivery Status", "Delivery Agent", "Delivery"],
      ["UC25 – View Admin Dashboard Statistics", "Admin", "Administration"],
      ["UC26 – Manage Delivery Zones", "Admin", "Administration"],
      ["UC27 – Manage Time Slots", "Admin", "Administration"],
      ["UC28 – Export Data", "Admin", "Administration"],
      ["UC29 – Rate & Review an Order", "Student", "Reviews"],
    ],
    [45, 25, 30]
  ),
  spacer(),

  h2("5.3 Data Design Solution"),
  para(
    "The database schema comprises 19 tables. The UML class diagram below represents the main entities, their attributes, operations, and relationships."
  ),
  spacer(),

  // ── Group 1: User core ──────────────────────────────────────────────────────
  h3("Group 1: User, Order & Wallet"),
  para("Central entities linking authentication, ordering, and payment."),
  spacer(),
  umlSideBySide([
    {
      width: 36,
      box: makeUmlBox(
        "User",
        [
          "+String  userID  [PK]",
          "+String  name",
          "+String  email   [UNIQUE]",
          "+String  password  [bcrypt]",
          "+String  role",
          "+Integer tickets",
        ],
        ["+register()", "+login()", "+me()"]
      ),
    },
    { width: 3, box: makeUmlBox(" ", [], []) },
    {
      width: 36,
      box: makeUmlBox(
        "Order",
        [
          "+String  orderID        [PK]",
          "+String  userID         [FK]",
          "+String  status",
          "+String  deliveryTypeID [FK]",
          "+Decimal totalPrice",
          "+Integer timeSlotID     [FK]",
        ],
        ["+place()", "+cancel()", "+updateStatus()"]
      ),
    },
    { width: 3, box: makeUmlBox(" ", [], []) },
    {
      width: 22,
      box: makeUmlBox(
        "Wallet",
        [
          "+String  walletID [PK]",
          "+String  userID   [FK]",
          "+Decimal balance",
        ],
        ["+topup()", "+debit()"]
      ),
    },
  ]),
  spacer(),
  umlRelLine("User", "1", "places", "*", "Order"),
  umlRelLine("User", "1", "owns", "1", "Wallet"),
  spacer(),

  // ── Group 2: Menu & Order Items ─────────────────────────────────────────────
  h3("Group 2: Menu & Order Items"),
  para("Entities describing what is ordered and what is on the menu."),
  spacer(),
  umlSideBySide([
    {
      width: 25,
      box: makeUmlBox(
        "Menu",
        [
          "+String  menuID      [PK]",
          "+String  name",
          "+String  description",
        ],
        []
      ),
    },
    { width: 3, box: makeUmlBox(" ", [], []) },
    {
      width: 36,
      box: makeUmlBox(
        "MenuItem",
        [
          "+String  menuItemID [PK]",
          "+String  menuID     [FK]",
          "+String  name",
          "+String  code       [UNIQUE]",
          "+Decimal price",
          "+Integer stock",
          "+Boolean isActive",
          "+String  imageUrl",
        ],
        ["+activate()", "+deactivate()", "+updateStock()"]
      ),
    },
    { width: 3, box: makeUmlBox(" ", [], []) },
    {
      width: 33,
      box: makeUmlBox(
        "OrderItem",
        [
          "+String  orderItemID [PK]",
          "+String  orderID     [FK]",
          "+String  menuItemID  [FK]",
          "+Integer quantity",
          "+Decimal unit_price",
        ],
        []
      ),
    },
  ]),
  spacer(),
  umlRelLine("Menu", "1", "contains", "*", "MenuItem"),
  umlRelLine("Order", "1", "includes", "*", "OrderItem"),
  umlRelLine("MenuItem", "1", "referenced by", "*", "OrderItem"),
  spacer(),

  // ── Group 3: Delivery & Payment ─────────────────────────────────────────────
  h3("Group 3: Delivery, Payment & Review"),
  para("Entities handling fulfillment, financial transactions, and customer feedback."),
  spacer(),
  umlSideBySide([
    {
      width: 30,
      box: makeUmlBox(
        "Delivery",
        [
          "+Integer id          [PK]",
          "+String  orderID     [FK, UNIQUE]",
          "+String  status",
          "+String  assignedTo  [FK]",
        ],
        ["+assign()", "+updateStatus()"]
      ),
    },
    { width: 3, box: makeUmlBox(" ", [], []) },
    {
      width: 33,
      box: makeUmlBox(
        "Payment",
        [
          "+String  paymentID       [PK]",
          "+String  orderID         [FK]",
          "+String  paymentMethodID [FK]",
          "+String  walletID        [FK]",
          "+Decimal amount",
          "+String  status",
        ],
        ["+process()", "+refund()"]
      ),
    },
    { width: 3, box: makeUmlBox(" ", [], []) },
    {
      width: 31,
      box: makeUmlBox(
        "Review",
        [
          "+Integer id       [PK]",
          "+String  orderID  [FK, UNIQUE]",
          "+String  userID   [FK]",
          "+Integer rating",
          "+String  comment",
        ],
        ["+submit()"]
      ),
    },
  ]),
  spacer(),
  umlRelLine("Order", "1", "has", "1", "Delivery"),
  umlRelLine("Order", "1", "generates", "*", "Payment"),
  umlRelLine("Order", "1", "receives", "1", "Review"),
  spacer(),

  // ── Group 4: Supporting Entities ────────────────────────────────────────────
  h3("Group 4: Supporting Entities"),
  para("Configuration and lookup entities used by the core domain."),
  spacer(),
  umlSideBySide([
    {
      width: 28,
      box: makeUmlBox(
        "DeliveryType",
        [
          "+String  deliveryTypeID [PK]",
          "+String  name",
          "+String  description",
          "+Boolean isActive",
        ],
        []
      ),
    },
    { width: 2, box: makeUmlBox(" ", [], []) },
    {
      width: 24,
      box: makeUmlBox(
        "TimeSlot",
        [
          "+Integer id    [PK]",
          "+String  label",
          "+String  startTime",
          "+String  endTime",
        ],
        []
      ),
    },
    { width: 2, box: makeUmlBox(" ", [], []) },
    {
      width: 22,
      box: makeUmlBox(
        "PaymentMethod",
        [
          "+String  id    [PK]",
          "+String  name",
        ],
        []
      ),
    },
    { width: 2, box: makeUmlBox(" ", [], []) },
    {
      width: 20,
      box: makeUmlBox(
        "WalletTx",
        [
          "+Integer id      [PK]",
          "+String  userID  [FK]",
          "+String  type",
          "+Decimal amount",
        ],
        []
      ),
    },
  ]),
  spacer(),
  umlRelLine("Order", "*", "uses", "1", "DeliveryType"),
  umlRelLine("Order", "*", "scheduled in", "1", "TimeSlot"),
  umlRelLine("Payment", "*", "uses", "1", "PaymentMethod"),
  umlRelLine("Wallet", "1", "records", "*", "WalletTx"),
  spacer(),

  // ── Group 5: Notification & security entities ────────────────────────────────
  h3("Group 5: Security & Notification Entities"),
  spacer(),
  umlSideBySide([
    {
      width: 38,
      box: makeUmlBox(
        "RefreshToken",
        [
          "+Integer id          [PK]",
          "+String  userID      [FK]",
          "+String  tokenHash   [SHA-256]",
          "+Date    expiresAt",
          "+Date    revokedAt",
        ],
        ["+revoke()"]
      ),
    },
    { width: 4, box: makeUmlBox(" ", [], []) },
    {
      width: 38,
      box: makeUmlBox(
        "UserDeviceToken",
        [
          "+Integer id       [PK]",
          "+String  userID   [FK]",
          "+String  token    (FCM)",
          "+Boolean isActive",
        ],
        ["+deactivate()"]
      ),
    },
    { width: 4, box: makeUmlBox(" ", [], []) },
    {
      width: 16,
      box: makeUmlBox(
        "Settings",
        [
          "+Integer id    [PK]",
          "+String  key",
          "+String  value",
        ],
        []
      ),
    },
  ]),
  spacer(),
  umlRelLine("User", "1", "holds", "*", "RefreshToken"),
  umlRelLine("User", "1", "has", "*", "UserDeviceToken"),
  spacer(),

  h2("5.4 Security and Network Design Solution"),

  h3("Security Architecture"),

  h4("1. Authentication & Session Management – Dual-Token JWT Strategy"),
  para(
    "The authentication system is based on a Dual-Token JWT strategy:"
  ),
  bullet("Access Token (JWT): Short-lived, sent in the Authorization: Bearer <token> HTTP header with every request. Contains the user ID and role payload. Never stored in the database."),
  bullet("Refresh Token: Long-lived (30 days), stored in the database as a SHA-256 hash. Enables secure token rotation. At each renewal, the old token is revoked and a new one is issued (rolling refresh)."),
  spacer(),
  ...diagram(
`Client                                    Backend
  |                                           |
  +--- POST /api/auth/login ----------------> |
  |    { email, password }                    |  bcrypt.compare()
  |                                           |
  | <---------- { token, refreshToken } ------+
  |            (JWT + Refresh Token)          |
  |                                           |
  +--- GET /api/orders [Bearer token] ------> |
  |                                           |  verifyToken()
  | <---------- [Protected response] ---------+  req.user injected
  |                                           |
  +--- POST /api/auth/refresh -------------> |
  |    { refreshToken }                       |  Revoke old token
  |                                           |  Issue new pair
  | <---------- { token, refreshToken } ------+
  |                                           |
  +--- POST /api/auth/logout -------------->  |
  |    { refreshToken }                       |  revokedAt = NOW()
  | <---------- { ok: true } ----------------+`
  ),
  spacer(),

  h4("2. Role-Based Access Control (RBAC)"),
  para(
    "Every API route is protected by two cascading middlewares:"
  ),
  bullet("auth.js: Verifies JWT validity and injects req.user (user ID + role) into the request context."),
  bullet("requireRole(['admin', 'staff']): Verifies that the authenticated user's role is in the allowed list. Returns HTTP 403 Forbidden if not."),
  spacer(),
  para("Example route protection:"),
  codeBlock("// Only admin and staff can list all orders"),
  codeBlock("router.get('/orders', auth, requireRole(['admin', 'staff']), listOrdersForAdmin);"),
  spacer(),

  h4("3. QR Payment Security"),
  para("The QR payment mechanism is secured by multiple layers:"),
  bullet("HMAC-SHA256 Signature: Each QR token contains a signature computed on the payload uid|amount|exp|orderId using a server-side secret key. Verification uses crypto.timingSafeEqual to resist timing attacks."),
  bullet("Time-Limited Token: The token is invalid 3 minutes after generation (TTL = 180,000ms)."),
  bullet("Pessimistic Database Lock: Wallet debit uses a SELECT ... FOR UPDATE lock to prevent concurrent double charges."),
  bullet("Idempotency Check: The system verifies whether the order has already been paid before any debit is performed."),
  spacer(),

  h4("4. Input Validation"),
  para(
    "All user inputs are validated against a Zod schema before any processing. Non-conforming schemas trigger a structured 400 Bad Request response, ensuring malformed data never reaches the database layer."
  ),
  spacer(),

  h4("5. HTTP Security Headers"),
  para(
    "Helmet.js is integrated to automatically configure recommended HTTP security headers (X-Content-Type-Options, X-Frame-Options, Referrer-Policy, etc.). The CORS policy restricts allowed origins via the CORS_ORIGINS environment variable."
  ),
  spacer(),

  h4("6. Rate Limiting"),
  para(
    "Authentication endpoints are subject to configurable rate limiting via environment variables (AUTH_RATE_LIMIT_WINDOW_MS, AUTH_RATE_LIMIT_MAX) to mitigate brute-force login attacks."
  ),
  spacer(),

  h3("Network Design"),
  para("The diagram below illustrates the network flows between all system components:"),
  spacer(),
  ...diagram(
`        WiFi Campus (LAN)
               |
+----------------------+      +----------------------+
|  Student Device      |      |  Staff Device        |
|  Flutter App         |      |  Flutter App         |
|  (Android)           |      |  (Android)           |
+----------+-----------+      +----------+-----------+
           |                             |
           |   HTTP/REST  +  WebSocket   |
           +----------+------------------+
                      |
           +----------v-----------+
           |   Node.js Backend    |
           |   Express v5         |  Port: 5000
           |   Socket.IO Server   |
           +---+----------+-------+
               |          |
    TCP:3306   |          |  HTTPS (FCM API)
               |          |
  +------------v--+   +---v---------------------+
  |  MySQL DB     |   |  Firebase Cloud Msg.    |
  |  (local)      |   |  Notifications pushed   |
  +---------------+   |  to student devices     |
                      +-------------------------+`
  ),
  spacer(),
  makeTable(
    ["Flow", "Protocol", "Description"],
    [
      ["Mobile -> Backend", "HTTP/REST", "API requests (orders, menu, payments, auth)"],
      ["Mobile <-> Backend", "WebSocket (Socket.IO)", "Real-time: new orders, order status updates"],
      ["Backend -> FCM", "HTTPS", "Push notification dispatch via Firebase Admin SDK"],
      ["FCM -> Mobile", "Google persistent connection", "Push notification delivery to the device"],
      ["Backend -> MySQL", "MySQL Protocol (TCP)", "Database queries via Sequelize ORM"],
      ["Mobile -> /uploads", "HTTP GET", "Menu item image retrieval"],
    ],
    [25, 25, 50]
  ),
  spacer(),

  h3("Network Configuration"),
  bullet("Development: CORS_ORIGINS=*, backend on http://localhost:5000. Android emulator accesses the backend via http://10.0.2.2:5000."),
  bullet("Production: CORS_ORIGINS=https://your-domain.ci. HTTPS mandatory. A reverse proxy (Nginx or Caddy) is recommended."),
  bullet("The database (MySQL port 3306) must remain accessible only from the backend process (no public exposure)."),
  spacer(),

  pageBreak(),
  new Paragraph({
    alignment: AlignmentType.CENTER,
    spacing: { before: 400, after: 400 },
    children: [
      new TextRun({
        text: "— End of Report —",
        bold: true,
        italics: true,
        size: 24,
        color: "595959",
        font: "Calibri",
      }),
    ],
  }),
  new Paragraph({
    alignment: AlignmentType.CENTER,
    children: [
      new TextRun({
        text: "IUGB Ordering Food Services  |  Technical and Functional Report",
        size: 20,
        color: "AAAAAA",
        font: "Calibri",
      }),
    ],
  }),
];

// ─── Build & Save ────────────────────────────────────────────────────────────

const doc = new Document({
  creator: "IUGB Ordering Food Services",
  title: "IUGB Ordering Food Services – Technical and Functional Report",
  description: "Full technical and functional report for the IUGB campus food ordering application.",
  styles: {
    paragraphStyles: [
      {
        id: "Heading1",
        name: "Heading 1",
        basedOn: "Normal",
        next: "Normal",
        run: {
          size: 36,
          bold: true,
          color: "1F4E79",
          font: "Calibri",
        },
        paragraph: {
          spacing: { before: 480, after: 240 },
          border: {
            bottom: { style: BorderStyle.SINGLE, size: 4, color: "2E75B6" },
          },
        },
      },
      {
        id: "Heading2",
        name: "Heading 2",
        basedOn: "Normal",
        next: "Normal",
        run: {
          size: 28,
          bold: true,
          color: "2E75B6",
          font: "Calibri",
        },
        paragraph: {
          spacing: { before: 360, after: 180 },
        },
      },
      {
        id: "Heading3",
        name: "Heading 3",
        basedOn: "Normal",
        next: "Normal",
        run: {
          size: 26,
          bold: true,
          color: "2E75B6",
          font: "Calibri",
          italics: true,
        },
        paragraph: {
          spacing: { before: 240, after: 120 },
        },
      },
      {
        id: "Heading4",
        name: "Heading 4",
        basedOn: "Normal",
        next: "Normal",
        run: {
          size: 24,
          bold: true,
          color: "404040",
          font: "Calibri",
        },
        paragraph: {
          spacing: { before: 180, after: 100 },
        },
      },
      {
        id: "Normal",
        name: "Normal",
        run: {
          size: 24,
          font: "Calibri",
        },
      },
      {
        id: "ListParagraph",
        name: "List Paragraph",
        basedOn: "Normal",
        run: {
          size: 24,
          font: "Calibri",
        },
      },
    ],
  },
  sections: [
    {
      properties: {
        page: {
          margin: {
            top: convertInchesToTwip(1),
            right: convertInchesToTwip(1.2),
            bottom: convertInchesToTwip(1),
            left: convertInchesToTwip(1.2),
          },
        },
      },
      children,
    },
  ],
});

const outputPath = path.join(__dirname, "..", "IUGB_Ordering_Report_v3.docx");
Packer.toBuffer(doc).then((buffer) => {
  fs.writeFileSync(outputPath, buffer);
  console.log(`✅ Report generated successfully: ${outputPath}`);
});
