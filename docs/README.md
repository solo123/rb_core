# Core Project Brief

## Overview
**Core** is a robust Ruby web application built on the **Sinatra** framework. It serves as the backend engine for a comprehensive merchant management and payment processing platform. The system is designed to handle complex business hierarchies, high-volume transaction processing, and automated financial settlements.

## Core Capabilities

### 1. Merchant Management
The system supports a multi-tiered merchant structure, allowing for flexible business models:
*   **Platform Merchants**: Core entities managing the overall platform.
*   **Tenant Merchants**: Sub-merchants operating under a platform.
*   **Partner Merchants**: External partners with specific business relationships.
*   **Features**: Merchant onboarding, status auditing, hierarchy management, and configuration inheritance.

### 2. Payment & Routing
*   **Unified Gateway**: Aggregates multiple payment channels (WeChat Pay, Alipay, Bank Direct Connections).
*   **Smart Routing**: Dynamic routing logic (`url_router`) to select the optimal payment channel based on merchant configuration, costs, and availability.
*   **Transaction Management**: Handles orders, refunds, and status synchronization.

### 3. Settlement & Financials
*   **Automated Billing**: Daily generation of bill summaries and details (`PooulDailyBill`).
*   **Reconciliation**: Tools for reconciling upstream bills (e.g., from banks or payment providers) with local records.
*   **Withdrawals**: Management of merchant fund withdrawals and automated transfers.

### 4. System & Security
*   **Access Control**: Role-based permissions and user management.
*   **Security**: Implementation of digital signatures (RSA, SM2) for secure communication with financial institutions.
*   **Monitoring**: Integrated with Sentry for error tracking and logging.

## Technical Architecture

*   **Language**: Ruby
*   **Web Framework**: Sinatra (utilizing `sinatra-async` for high-concurrency handling).
*   **Database**:
    *   **MongoDB (Mongoid)**: Primary data store for flexible document modeling (Merchants, Orders, Logs).
    *   **MySQL**: Secondary storage for specific relational data needs.
*   **Background Processing**: Custom scripts and job runners for batch processing (located in `script/`).
*   **Infrastructure**: Redis is used for caching and potentially queue management.

## Key Directory Structure

*   **`app_base.rb`**: Core application class and configuration.
*   **`url_router/`**: API endpoint definitions organized by functional modules (Web, CMS, System).
*   **`model2/`**: Domain models encapsulating business logic and data access.
*   **`lib/` & `helper/`**: Shared utilities and helper modules.
*   **`docs/`**: Project documentation.

### Detailed Tree

```
.
├── app_base.rb         # Application base class and configuration
├── config.ru           # Rack entry point
├── Gemfile             # Dependencies
├── url_router/         # API Routes
│   ├── web/            # Public/Web API endpoints
│   ├── cms/            # CMS API endpoints
│   ├── sys.rb          # System-level routes
│   └── paygate.rb      # Payment gateway routes
├── model2/             # Domain Models (Mongoid)
│   ├── merchant.rb     # Core Merchant model (STI)
│   ├── order.rb        # Order processing
│   └── ...
├── lib/                # Shared libraries
├── helper/             # Application helpers
├── script/             # Utility scripts and background jobs
└── docs/               # Documentation
    ├── README.md       # Project brief
    └── structure.md    # Detailed structure analysis
```
