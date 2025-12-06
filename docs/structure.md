# Project Structure Report

## Overview
This project is a Ruby web application built using the **Sinatra** framework (specifically `sinatra-async` and `sinatra-base`). It primarily uses **MongoDB** (via `mongoid`) for data storage, with some **MySQL** (`mysql2`) usage. The application handles complex business logic related to merchants, payments, and settlements.

## Key Technologies
-   **Language**: Ruby
-   **Web Framework**: Sinatra
-   **Database**: MongoDB (Mongoid), MySQL
-   **Server**: Thin / Rainbows (implied by Gemfile groups)
-   **Background Jobs**: Custom scripts (e.g., `script` directory, root scripts)
-   **Error Tracking**: Sentry (Raven)

## Entry Point
-   **`config.ru`**: The Rack configuration file. It initializes the application, loads dependencies, and mounts the application.
    -   Loads `app_base.rb` (Base class).
    -   Loads `url_router` (Routes).
    -   Configures Sentry for error tracking.

## Directory Structure

### Root Directory
-   `app_base.rb`: Defines `Ns::AppBase`, the base class for the application, inheriting from `Sinatra::Base`. It handles request logging, error handling, and common setup.
-   `config.ru`: Entry point for the Rack server.
-   `Gemfile`: Ruby dependencies.
-   `auto_load/`: Likely contains auto-loading logic.
-   `script/`: Contains utility scripts.
-   `*.rb`: Various standalone scripts for batch processing, billing, etc. (e.g., `batch.rb`, `pull_bills.rb`).

### `url_router/`
Contains the API route definitions. Routes are organized by namespaces and modules.
-   **`web/`**: Routes for the web interface or public API.
    -   `public.rb`: Publicly accessible endpoints.
    -   `cms/`: Routes for the Content Management System.
-   **`v2/`**: Version 2 of the API.
-   **`sys.rb`**, **`paygate.rb`**: Specific functional modules.

Routes are defined using Sinatra's DSL (e.g., `get`, `post`) within classes that inherit from `Ns::AppBase`.

### `model2/`
Contains the domain models and business logic. This appears to be the primary data layer.
-   **`merchant.rb`**: A core model representing merchants. It demonstrates **Single Table Inheritance (STI)** with subclasses like `PlatformMerchant`, `TenantMerchant`, `PartnerMerchant`.
-   **`order.rb`, `pay_order.rb`**: Order processing models.
-   **`user.rb`**: User management.
-   **`sys_config.rb`**: System configuration.

### `config/`
Configuration files for the application (database, environment, etc.).

### `lib/`
Shared library code and utilities.

### `helper/`
Helper modules included in the application (e.g., `BaseHelpers` in `app_base.rb`).

## Key Components

### `Ns::AppBase` (`app_base.rb`)
The foundation of the application.
-   Configures Sinatra settings (logging, errors).
-   Defines `before` and `after` filters for request processing (e.g., IP limiting, logging).
-   Handles global error management.

### Data Models (`model2/`)
-   **Mongoid**: Used for MongoDB interaction.
-   **Inheritance**: Extensive use of inheritance in models (e.g., `Merchant` hierarchy).
-   **Business Logic**: Models contain significant business logic, not just data definitions.

## Architecture Patterns
-   **Monolithic**: The application appears to be a monolithic structure with logical separation via directories.
-   **Service-Oriented (Internal)**: The `url_router` suggests separation of concerns (Web, CMS, System, Paygate).
-   **Async**: Usage of `sinatra-async` and `EM::Deferrable` suggests asynchronous request handling, likely for performance in I/O-bound operations.
