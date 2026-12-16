# frozen_string_literal: true

require 'test_helper'
require 'webmock/minitest'

module StaxPayments
  class TestAch < Minitest::Test
    BASE = StaxPayments::Client::API_BASE_URL

    def setup
      @client = StaxPayments::Client.new(api_key: 'test_key')

      @bank_args = {
        customer_id: 'cus-1',
        person_name: 'Acme Apparel',
        bank_account: '9876543210',
        bank_routing: '021000021',
        bank_name: 'Chase',
        bank_type: 'checking',
        bank_holder_type: 'business'
      }

      @ach_transaction = {
        id: 'txn-1',
        type: 'charge',
        method: 'bank',
        success: true,
        total: 125.5,
        total_refunded: 0,
        pre_auth: false,
        is_voided: false,
        is_voidable: true,
        is_refundable: false,
        is_settling: nil,
        settled_at: nil,
        payment_method_id: 'pm-1',
        child_transactions: []
      }
    end

    def json(body, status = 200)
      { status: status, body: body.to_json, headers: { 'Content-Type' => 'application/json' } }
    end

    # --- create_bank_payment_method -------------------------------------------------------

    def test_create_bank_payment_method_posts_method_bank
      stub = stub_request(:post, "#{BASE}/payment-method")
             .with(body: hash_including('method' => 'bank', 'bank_holder_type' => 'business'),
                   headers: { 'Authorization' => 'Bearer test_key' })
             .to_return(json(id: 'pm-1', method: 'bank', bank_name: 'Chase'))

      payment_method = @client.create_bank_payment_method(@bank_args)

      assert_requested stub
      assert_instance_of StaxPayments::PaymentMethod, payment_method
      assert payment_method.bank?
    end

    def test_business_account_may_use_a_single_word_company_name
      stub_request(:post, "#{BASE}/payment-method").to_return(json(id: 'pm-1', method: 'bank'))

      result = @client.create_bank_payment_method(@bank_args.merge(person_name: 'Acme'))

      assert_instance_of StaxPayments::PaymentMethod, result
    end

    def test_personal_account_still_needs_first_and_last_name
      error = assert_raises(StaxPayments::StaxError) do
        @client.create_bank_payment_method(@bank_args.merge(person_name: 'Bob', bank_holder_type: 'personal'))
      end
      assert_match(/first and last name/, error.message)
    end

    def test_missing_routing_number_raises_a_stax_error_with_the_message
      error = assert_raises(StaxPayments::StaxError) do
        @client.create_bank_payment_method(@bank_args.except(:bank_routing))
      end
      assert_equal 'The bank_routing field is required for bank payment methods', error.message
    end

    # --- charging -------------------------------------------------------------------------

    def test_charge_defaults_pre_auth_to_false
      stub = stub_request(:post, "#{BASE}/charge")
             .with(body: hash_including('payment_method_id' => 'pm-1', 'total' => 125.5, 'pre_auth' => false))
             .to_return(json(@ach_transaction))

      txn = @client.charge_payment_method(payment_method_id: 'pm-1', total: 125.5, meta: { payment_note: 'Invoice 42' })

      assert_requested stub
      assert txn.ach?
      assert txn.successful?
      assert txn.voidable?
      refute txn.settled?
    end

    def test_charge_failure_returns_stax_error_with_field_messages
      stub_request(:post, "#{BASE}/charge")
        .to_return(json({ payment_method_id: ['The selected payment method id is invalid.'] }, 422))

      result = @client.charge_payment_method(payment_method_id: 'bad', total: 10, meta: {})

      assert_instance_of StaxPayments::StaxError, result
      assert_equal 422, result.code
      assert_equal 'The selected payment method id is invalid.', result.message
    end

    # --- transactions ---------------------------------------------------------------------

    def test_transaction_reads_the_unwrapped_object
      stub_request(:get, "#{BASE}/transaction/txn-1").to_return(json(@ach_transaction))

      txn = @client.transaction('txn-1')

      assert_equal 'txn-1', txn.id
      assert txn.ach?
    end

    def test_ach_transactions_filters_by_bank_and_reads_paged_data
      stub = stub_request(:get, "#{BASE}/transaction")
             .with(query: { method: 'bank', customer_id: 'cus-1' })
             .to_return(json(total: 1, per_page: 20, current_page: 1, last_page: 1, data: [@ach_transaction]))

      result = @client.ach_transactions(customer_id: 'cus-1')

      assert_requested stub
      assert_equal 1, result[:pagination][:total]
      assert_equal ['txn-1'], result[:transactions].map(&:id)
    end

    def test_void_or_refund_sends_total_as_query_param
      stub = stub_request(:post, "#{BASE}/transaction/txn-1/void-or-refund")
             .with(query: { total: '20.0' })
             .to_return(json(@ach_transaction.merge(total_refunded: 20.0, is_refundable: true)))

      txn = @client.void_or_refund_transaction('txn-1', total: 20.0)

      assert_requested stub
      assert txn.refunded?
      assert_in_delta 105.5, txn.remaining_refundable_amount
    end

    def test_void_or_refund_without_total
      stub = stub_request(:post, "#{BASE}/transaction/txn-1/void-or-refund")
             .to_return(json(@ach_transaction.merge(is_voided: true, is_voidable: false)))

      txn = @client.void_or_refund_transaction('txn-1')

      assert_requested stub
      assert txn.voided?
    end

    # --- ACH rejects ----------------------------------------------------------------------

    def test_ach_rejects_uses_camel_case_dates
      stub = stub_request(:get, "#{BASE}/query/statement/v3/ach-rejects")
             .with(query: { startDate: '2026-12-01', endDate: '2026-12-15' })
             .to_return(json(
                          total: 1, per_page: 1000, current_page: 1, last_page: 1,
                          summary: { ach_reject_transaction_count: 1, ach_reject_fee_amount: 25 },
                          data: [{
                            ach_reject_transaction_id: 'rej-1',
                            ach_reject_transaction_amount: 125.5,
                            ach_reject_transaction_timing: 'post_payout',
                            original_transaction_id: 'txn-1',
                            ach_reject_fee_amount: 25
                          }]
                        ))

      result = @client.ach_rejects(Date.new(2026, 12, 1), '2026-12-15')

      assert_requested stub
      assert_equal 1, result[:summary][:ach_reject_transaction_count]
      reject = result[:ach_rejects].first
      assert_instance_of StaxPayments::AchReject, reject
      assert_equal 'txn-1', reject.original_transaction_id
      assert reject.post_payout?
    end

    def test_ach_rejects_rejects_bad_dates
      assert_raises(StaxPayments::StaxError) { @client.ach_rejects('12/01/2026', '2026-12-15') }
    end
  end
end
