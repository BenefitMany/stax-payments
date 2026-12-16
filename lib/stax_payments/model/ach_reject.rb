# frozen_string_literal: true

module StaxPayments
  # A returned (rejected) ACH payment, from GET /query/statement/v3/ach-rejects.
  class AchReject < StaxModel
    # Attributes:
    # - ach_reject_transaction_id: The Stax transaction recording the return
    # - ach_reject_transaction_created_at: When the return was recorded
    # - ach_reject_transaction_amount: The amount returned, in dollars
    # - ach_reject_transaction_timing: When the return landed relative to payout (e.g. 'post_payout')
    # - original_transaction_id: The ACH charge that was returned
    # - original_transaction_created_at: When the original charge was made
    # - original_transaction_amount: The original charge amount, in dollars
    # - deposit_id: The deposit the return was taken from
    # - ach_reject_fee_id: The fee charged for the return
    # - ach_reject_fee_amount: The fee amount, in dollars
    # - ach_reject_fee_deducted_at: When the fee was deducted

    def post_payout?
      ach_reject_transaction_timing == 'post_payout'
    end
  end
end
