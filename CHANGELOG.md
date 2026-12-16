# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.0] - 2026-12-15

### Added
- ACH (bank account) payments:
  - `create_bank_payment_method` to save a bank account for a customer
  - `ach_transactions` to list bank (ACH) transactions
  - `ach_rejects` and the `AchReject` model for returned ACH payments (`GET /query/statement/v3/ach-rejects`)
- `Transaction` helpers for ACH and settlement: `ach?`, `card?`, `voidable?`, `refundable?`, `settling?`, `batched?`, `settled?`
- Stax validation errors (`{ field: ["message"] }`) are turned into a readable `StaxError#message`

### Changed
- **Breaking:** `transactions` now calls `GET /transaction` and returns `{ pagination:, transactions: }` instead of an array
- `transaction`, `update_transaction` and `void_or_refund_transaction` now use the documented `/transaction/:id` paths
  and read the unwrapped response; `void_or_refund_transaction` sends `total` as a query parameter
- **Breaking:** `Transaction` helpers now follow the Stax fields (`total` in dollars, boolean `success`, `is_*` flags).
  Removed `amount_in_dollars`, `authorization?`, `completed?` and the computed `total_refunded` (the API's own
  `total_refunded` field is now returned as-is)
- `charge_payment_method` defaults `pre_auth` to `false`
- A business bank account may use a one-word company name as `person_name`

### Fixed
- Validation errors raised `NoMethodError` instead of `StaxError` because `StaxError` only accepted an HTTP response
- `PaymentMethod#card?`/`#bank?` and the `Transaction` helpers no longer call `Object#method` when `method` is missing
- The client no longer prints every request URL and response body to stdout

### Added
- Added `send_invoice_email` method to send invoices via email with optional CC recipients
- Added `send_invoice_sms` method to send invoices via SMS with optional custom message
- Added `charge_payment_method` method to charge a payment method and create a transaction
- Added `capture_transaction` method to capture a pre-authorized transaction
- Added `void_transaction` method to void a transaction that hasn't been settled
- Added `refund_transaction` method to refund a transaction with a specific amount
- Added `verify_payment_method` method to verify a payment method with a small pre-authorization
- Added `credit_payment_method` method to credit (refund) a payment method
- Added payment methods functionality with the following methods:
  - `payment_methods` to list all payment methods for a merchant with filtering options
  - `payment_method` to get a specific payment method by ID
  - `customer_payment_methods` to list all payment methods for a specific customer using the dedicated endpoint
  - `delete_payment_method` to delete a payment method
  - `create_payment_method` to create a new card or bank payment method for a customer
  - `update_payment_method` to update an existing payment method's details
  - `share_payment_method` to share a payment method with a third party using a gateway token
  - `review_surcharge` to check surcharge information for a transaction before processing it
- Enhanced `PaymentMethod` model with support for meta data and bin type information, including helper methods for card display, routing display, account display, and card type (debit/credit)

### Changed
- Updated `delete_invoice` method to return the invoice object instead of a boolean value, matching the API documentation
- Updated `delete_payment_method` method to return the payment method object instead of a boolean value, matching the API documentation

## [0.1.0] - 2023-02-28

### Added
- Initial release
- Basic API client structure
- Support for Customers, Payments, Transactions, Cards, Bank Accounts
- Support for Invoices, Subscriptions, Plans, Refunds, Webhooks 