# frozen_string_literal: true

module StaxPayments
  class Client
    module Transactions
      # List and filter transactions
      # @see https://docs.staxpayments.com/reference/list-and-filter-all-transactions
      # @param args [Hash] Optional query parameters
      # @option args [String] :start_date Only transactions on or after this date (YYYY-MM-DD)
      # @option args [String] :end_date Only transactions on or before this date (YYYY-MM-DD)
      # @option args [String] :type Transaction type (e.g. 'charge', 'refund', 'void')
      # @option args [String] :status Transaction status (e.g. 'SUCCESS', 'FAILED', 'PENDING')
      # @option args [String] :method Payment method type ('card' or 'bank'); use 'bank' for ACH
      # @option args [String] :customer_id Filter by customer ID
      # @option args [String] :payment_method_id Filter by payment method ID
      # @option args [Integer] :per_page Results per page (1-200)
      # @option args [Integer] :page Page number
      # @option args [String] :sort Sort field (e.g. 'created_at', 'total')
      # @option args [String] :order 'ASC' or 'DESC'
      # @return [Hash, StaxError] { pagination: Hash, transactions: Array<StaxPayments::Transaction> }
      # @example
      #   result = client.transactions(method: 'bank', start_date: '2026-12-01')
      #   result[:transactions].each { |txn| puts "#{txn.id} #{txn.total} settled=#{txn.settled?}" }
      def transactions(args = {})
        results = process_request(:get, '/transaction', params: args)
        return results if results.is_a?(StaxError)

        # The docs describe a paginated list; accept a bare array as well.
        rows = results.is_a?(Array) ? results : (results[:data] || [])
        pagination = if results.is_a?(Hash)
                       results.slice(:total, :per_page, :current_page, :last_page,
                                     :next_page_url, :prev_page_url, :from, :to)
                     else
                       {}
                     end

        {
          pagination: pagination,
          transactions: rows.map { |row| StaxPayments::Transaction.new(row) }
        }
      end
      alias list_transactions transactions

      # Get a specific transaction
      # @see https://docs.staxpayments.com/reference/get-a-transactions-information
      # @param transaction_id [String] The ID of the transaction to retrieve
      # @return [StaxPayments::Transaction, StaxError] The transaction object
      # @example
      #   txn = client.transaction('7f1f2c56-...')
      #   txn.ach?      # => true for bank (ACH) transactions
      #   txn.settled?  # => true once Stax has settled it
      def transaction(transaction_id)
        result = process_request(:get, "/transaction/#{transaction_id}")
        return result if result.is_a?(StaxError)

        StaxPayments::Transaction.new(result)
      end
      alias get_transaction transaction

      # Update a transaction
      # @param transaction_id [String] The ID of the transaction to update
      # @param args [Hash] Update parameters
      # @return [StaxPayments::Transaction, StaxError] The updated transaction object
      def update_transaction(transaction_id, args = {})
        result = process_request(:put, "/transaction/#{transaction_id}", body: args)
        return result if result.is_a?(StaxError)

        StaxPayments::Transaction.new(result)
      end

      # Void the transaction if it has not been batched yet, otherwise refund it.
      # This is the safest way to reverse an ACH payment, because whether it can be
      # voided depends on whether the nightly batch (around 8 pm EST) has run.
      # @see https://docs.staxpayments.com/reference/void-or-refund-transaction
      # @param transaction_id [String] The ID of the transaction to void or refund
      # @param args [Hash] Optional parameters
      # @option args [Float, String] :total Amount to refund (partial refunds only; partial voids are not supported)
      # @return [StaxPayments::Transaction, StaxError] The original transaction, with the void or refund in child_transactions
      def void_or_refund_transaction(transaction_id, args = {})
        params = args[:total].nil? ? {} : { total: args[:total] }
        result = process_request(:post, "/transaction/#{transaction_id}/void-or-refund", params: params)
        return result if result.is_a?(StaxError)

        StaxPayments::Transaction.new(result)
      end

      # Search transactions with advanced filtering
      # @param args [Hash] Search parameters
      # @option args [String] :customer_id Filter by customer ID
      # @option args [String] :payment_method_id Filter by payment method ID
      # @option args [String] :status Filter by status
      # @option args [String] :type Filter by type
      # @option args [String] :reference_id Filter by reference ID
      # @option args [String] :order_id Filter by order ID
      # @option args [String] :invoice_id Filter by invoice ID
      # @option args [String] :start_date Filter by start date (ISO 8601 format)
      # @option args [String] :end_date Filter by end date (ISO 8601 format)
      # @option args [Float] :min_amount Filter by minimum amount
      # @option args [Float] :max_amount Filter by maximum amount
      # @option args [Integer] :page Page number for pagination
      # @option args [Integer] :per_page Number of results per page
      # @return [Array<StaxPayments::Transaction>] Array of transaction objects
      def search_transactions(args = {})
        results = process_request(:post, '/transactions/search', body: args)
        return results if results.is_a?(StaxError)

        results[:transactions]&.map { |result| StaxPayments::Transaction.new(result) } || []
      end

      # Get transaction summary (aggregated data)
      # @param args [Hash] Filter parameters
      # @option args [String] :start_date Start date for summary (ISO 8601 format)
      # @option args [String] :end_date End date for summary (ISO 8601 format)
      # @option args [String] :group_by Group by parameter (e.g., 'day', 'week', 'month')
      # @return [Hash] Transaction summary data
      def transaction_summary(args = {})
        result = process_request(:get, '/transactions/summary', params: args)
        return result if result.is_a?(StaxError)

        result[:summary]
      end

      # Export transactions to a file (CSV or JSON)
      # @param args [Hash] Export parameters
      # @option args [String] :format Export format ('csv' or 'json')
      # @option args [String] :start_date Filter by start date (ISO 8601 format)
      # @option args [String] :end_date Filter by end date (ISO 8601 format)
      # @option args [String] :status Filter by status
      # @option args [String] :type Filter by type
      # @return [String] URL to download the exported file
      def export_transactions(args = {})
        result = process_request(:post, '/transactions/export', body: args)
        return result if result.is_a?(StaxError)

        result[:export_url]
      end

      # Email a transaction receipt
      # @param transaction_id [String] The ID of the transaction
      # @param args [Hash] Optional parameters
      # @option args [Array<String>] :cc_emails Additional email addresses to CC
      # @return [Boolean] Success status
      def email_transaction_receipt(transaction_id, args = {})
        result = process_request(:post, "/transactions/#{transaction_id}/email", body: args)
        return result if result.is_a?(StaxError)

        result[:success] == 1
      end

      # Send a transaction receipt via SMS
      # @param transaction_id [String] The ID of the transaction
      # @param args [Hash] Optional parameters
      # @option args [Array<String>] :cc_phones Additional phone numbers to CC
      # @return [Boolean] Success status
      def sms_transaction_receipt(transaction_id, args = {})
        result = process_request(:post, "/transactions/#{transaction_id}/sms", body: args)
        return result if result.is_a?(StaxError)

        result[:success] == 1
      end

      # Get a transaction's funding instructions
      # @param transaction_id [String] The ID of the transaction
      # @return [Array<Hash>] Funding instructions
      def transaction_funding(transaction_id)
        result = process_request(:get, "/transactions/#{transaction_id}/funding")
        return result if result.is_a?(StaxError)

        result[:funding]
      end

      # Capture a pre-authorized transaction
      # @param transaction_id [String] The ID of the pre-authorized transaction to capture
      # @param args [Hash] Optional parameters
      # @option args [Float] :total The amount to capture (must be less than or equal to the pre-auth amount)
      # @return [StaxPayments::Transaction] The captured transaction object
      # @example
      #   # Capture the full amount of a pre-authorized transaction
      #   transaction = client.capture_transaction('txn_123456789')
      #
      #   # Capture a partial amount of a pre-authorized transaction
      #   transaction = client.capture_transaction('txn_123456789', { total: 5.00 })
      def capture_transaction(transaction_id, args = {})
        result = process_request(:post, "/transaction/#{transaction_id}/capture", body: args)
        return result if result.is_a?(StaxError)

        StaxPayments::Transaction.new(result)
      end

      # Void a transaction
      # @param transaction_id [String] The ID of the transaction to void
      # @return [StaxPayments::Transaction] The voided transaction object
      # @example
      #   # Void a transaction
      #   transaction = client.void_transaction('txn_123456789')
      #   puts "Transaction voided: #{transaction.is_voided}"
      def void_transaction(transaction_id)
        result = process_request(:post, "/transaction/#{transaction_id}/void")
        return result if result.is_a?(StaxError)

        StaxPayments::Transaction.new(result)
      end

      # Refund a transaction
      # @param transaction_id [String] The ID of the transaction to refund
      # @param args [Hash] Optional parameters
      # @option args [Float, String] :total (required) Amount to refund in dollars and cents
      # @return [StaxPayments::Transaction] The refunded transaction object
      # @example
      #   # Refund a transaction
      #   transaction = client.refund_transaction('txn_123456789', { total: 5.00 })
      #   puts "Transaction refunded: #{transaction.total_refunded}"
      #   puts "Child transactions: #{transaction.child_transactions.length}"
      def refund_transaction(transaction_id, args = {})
        # Validate that total is provided
        raise StaxPayments::StaxError.new('Total amount is required for refund') if args[:total].nil?

        result = process_request(:post, "/transaction/#{transaction_id}/refund", body: args)
        return result if result.is_a?(StaxError)

        StaxPayments::Transaction.new(result)
      end
    end
  end
end
