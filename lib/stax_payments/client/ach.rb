# frozen_string_literal: true

module StaxPayments
  class Client
    # ACH (bank account) payments.
    #
    # Stax has no separate ACH charge endpoint: save a bank payment method, then charge it
    # with #charge_payment_method like a card. What is different about ACH:
    # - Bank payment methods cannot be verified (#verify_payment_method) or pre-authorized.
    # - Money moves after the nightly batch (around 8 pm EST). Until then the charge can be
    #   voided; after that it can only be refunded. #void_or_refund_transaction picks for you.
    # - A charge can be returned by the customer's bank days after it succeeded. Returns are
    #   reported by #ach_rejects, linked back by original_transaction_id.
    module Ach
      DATE_FORMAT = /\A\d{4}-\d{2}-\d{2}\z/.freeze

      # Save a bank account (ACH) payment method for a customer.
      # Prefer tokenizing the account in the browser with Stax.js, so account numbers never
      # reach your server; use this when you already hold the details server-side.
      # @see https://docs.staxpayments.com/reference/create-a-payment-method-copy
      # @param args [Hash] Bank account details
      # @option args [String] :customer_id (required) The Stax customer ID
      # @option args [String] :person_name (required) Account holder name; for a business account, the company name
      # @option args [String] :bank_account (required) Account number
      # @option args [String] :bank_routing (required) Routing number
      # @option args [String] :bank_name (required) Bank name
      # @option args [String] :bank_type (required) 'checking' or 'savings'
      # @option args [String] :bank_holder_type (required) 'personal' or 'business'
      # @return [StaxPayments::PaymentMethod, StaxError]
      # @example
      #   payment_method = client.create_bank_payment_method(
      #     customer_id: 'ed641b85-afa2-4413-9f30-b37aa719aeaf',
      #     person_name: 'Acme Apparel',
      #     bank_account: '9876543210',
      #     bank_routing: '021000021',
      #     bank_name: 'Chase',
      #     bank_type: 'checking',
      #     bank_holder_type: 'business'
      #   )
      def create_bank_payment_method(args = {})
        create_payment_method(args.merge(method: 'bank'))
      end

      # List ACH (bank) transactions. Takes the same filters as #transactions.
      # @param args [Hash] Optional filters (start_date, end_date, status, customer_id, per_page, page, ...)
      # @return [Hash, StaxError] { pagination: Hash, transactions: Array<StaxPayments::Transaction> }
      def ach_transactions(args = {})
        transactions(args.merge(method: 'bank'))
      end

      # ACH rejections (returned ACH payments) between two dates.
      # @see https://docs.staxpayments.com/reference/ach-rejections
      # @param start_date [String, Date] First day to include (YYYY-MM-DD)
      # @param end_date [String, Date] Last day to include (YYYY-MM-DD)
      # @param args [Hash] Optional extra query parameters (e.g. page)
      # @return [Hash, StaxError] { pagination: Hash, summary: Hash, ach_rejects: Array<StaxPayments::AchReject> }
      # @example
      #   result = client.ach_rejects('2026-12-01', '2026-12-15')
      #   result[:ach_rejects].each do |reject|
      #     puts "#{reject.original_transaction_id} returned #{reject.ach_reject_transaction_amount}"
      #   end
      def ach_rejects(start_date, end_date, args = {})
        start_date = start_date.to_s
        end_date = end_date.to_s
        raise StaxError, 'start_date must be in the format YYYY-MM-DD' unless start_date.match?(DATE_FORMAT)
        raise StaxError, 'end_date must be in the format YYYY-MM-DD' unless end_date.match?(DATE_FORMAT)

        # This reporting endpoint takes camelCase date params, unlike the transaction list.
        params = args.merge(startDate: start_date, endDate: end_date)
        results = process_request(:get, '/query/statement/v3/ach-rejects', params: params)
        return results if results.is_a?(StaxError)

        {
          pagination: results.slice(:total, :per_page, :current_page, :last_page,
                                    :next_page_url, :prev_page_url, :from, :to),
          summary: results[:summary] || {},
          ach_rejects: (results[:data] || []).map { |row| StaxPayments::AchReject.new(row) }
        }
      end
    end
  end
end
