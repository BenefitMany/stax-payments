# frozen_string_literal: true

require 'test_helper'

class TestTransaction < Minitest::Test
  def setup
    @transaction_data = {
      id: 'txn_123456789',
      type: 'charge',
      method: 'card',
      success: true,
      total: 26.0,
      total_refunded: 0,
      pre_auth: false,
      is_voided: false,
      is_voidable: true,
      is_refundable: false,
      settled_at: nil,
      customer_id: 'cus_123456789',
      payment_method_id: 'pm_123456789',
      invoice_id: 'inv_123456789',
      child_transactions: []
    }
    @transaction = StaxPayments::Transaction.new(@transaction_data)
  end

  def test_initialization
    assert_equal 'txn_123456789', @transaction.id
    assert_equal 26.0, @transaction.total
    assert_equal 'charge', @transaction.type
    assert_equal 'card', @transaction.method
    assert_equal 'cus_123456789', @transaction.customer_id
    assert_equal 'pm_123456789', @transaction.payment_method_id
    assert_equal 'inv_123456789', @transaction.invoice_id
  end

  def test_payment_method_type
    assert @transaction.card?
    refute @transaction.ach?

    ach = StaxPayments::Transaction.new(@transaction_data.merge(method: 'bank'))
    assert ach.ach?
    assert ach.bank?
    refute ach.card?
  end

  def test_missing_method_does_not_call_object_method
    transaction = StaxPayments::Transaction.new(id: 'txn')
    refute transaction.ach?
    refute transaction.card?
    refute transaction.charge?
  end

  def test_success_and_status
    assert @transaction.successful?
    refute @transaction.failed?

    failed = StaxPayments::Transaction.new(@transaction_data.merge(success: false, message: 'Declined'))
    refute failed.successful?
    assert failed.failed?

    pending = StaxPayments::Transaction.new(@transaction_data.merge(status: 'PENDING'))
    assert pending.pending?
  end

  def test_type_helpers
    assert @transaction.charge?
    refute @transaction.refund?
    assert StaxPayments::Transaction.new(type: 'void').void?
    assert StaxPayments::Transaction.new(type: 'capture').capture?
  end

  def test_void_and_refund_flags
    assert @transaction.voidable?
    refute @transaction.refundable?
    refute @transaction.voided?
    refute @transaction.settled?

    settled = StaxPayments::Transaction.new(
      @transaction_data.merge(is_voidable: false, is_refundable: true, settled_at: '2026-12-15 01:00:00')
    )
    assert settled.settled?
    assert settled.refundable?
    refute settled.voidable?
  end

  def test_refund_amounts
    partial = StaxPayments::Transaction.new(@transaction_data.merge(is_refundable: true, total_refunded: 6.0))
    assert partial.refunded?
    refute partial.fully_refunded?
    assert_in_delta 20.0, partial.remaining_refundable_amount

    full = StaxPayments::Transaction.new(@transaction_data.merge(is_refundable: true, total_refunded: 26.0))
    assert full.fully_refunded?
    assert_in_delta 0.0, full.remaining_refundable_amount

    assert_in_delta 0.0, @transaction.remaining_refundable_amount # not refundable yet
  end
end
