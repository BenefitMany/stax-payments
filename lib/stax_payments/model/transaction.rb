# frozen_string_literal: true

module StaxPayments
  class Transaction < StaxModel
    # Transaction attributes from the Stax API (GET /transaction/{id}):
    # - id: The unique identifier for the transaction
    # - type: 'charge', 'pre_auth', 'capture', 'void', 'refund', ...
    # - success: true when the gateway accepted the transaction
    # - message: The gateway's message (set on failures)
    # - status: e.g. 'SUCCESS', 'FAILED', 'PENDING' (not present on every response)
    # - total: The amount in dollars (e.g. 26.0)
    # - total_refunded: The amount refunded so far, in dollars
    # - method: The payment method type: 'card' or 'bank' (ACH)
    # - pre_auth: Whether the transaction is a pre-authorization
    # - is_voided, is_voidable, is_refundable, is_settling, is_captured: Status flags
    # - batched_at, settled_at: Set once the transaction is batched / settled
    # - customer_id, payment_method_id, invoice_id, reference_id, idempotency_id
    # - meta: Free-form metadata sent with the charge
    # - child_transactions: Voids and refunds against this transaction
    # - payment_method, customer: Nested objects
    # - created_at, updated_at

    # The payment method type
    def ach?
      self[:method] == 'bank'
    end
    alias bank? ach?

    def card?
      self[:method] == 'card'
    end

    # Did the gateway accept the transaction?
    def successful?
      [true, 1, '1', 'true'].include?(success)
    end

    def failed?
      !successful? || status_is?('FAILED')
    end

    def pending?
      status_is?('PENDING')
    end

    # Transaction type helpers
    def charge?
      self[:type] == 'charge'
    end

    def refund?
      self[:type] == 'refund'
    end

    def void?
      self[:type] == 'void'
    end

    def capture?
      self[:type] == 'capture'
    end

    def pre_auth?
      flag?(pre_auth)
    end

    # Status flags
    def voided?
      flag?(is_voided)
    end

    def voidable?
      flag?(is_voidable)
    end

    def refundable?
      flag?(is_refundable)
    end

    # Stax is in the middle of settling the transaction
    def settling?
      flag?(is_settling)
    end

    def batched?
      !batched_at.nil?
    end

    def settled?
      !settled_at.nil?
    end

    def has_child_transactions?
      !child_transactions.nil? && !child_transactions.empty?
    end

    def refunded?
      total_refunded.to_f.positive?
    end

    def fully_refunded?
      total.to_f.positive? && total_refunded.to_f >= total.to_f
    end

    # Amount (in dollars) that can still be refunded
    def remaining_refundable_amount
      return 0.0 unless refundable?

      [(total.to_f - total_refunded.to_f).round(2), 0.0].max
    end

    private

    def flag?(value)
      [true, 1, '1', 'true'].include?(value)
    end

    def status_is?(value)
      status.to_s.upcase == value
    end
  end
end
