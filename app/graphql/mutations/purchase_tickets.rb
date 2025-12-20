module Mutations
  class PurchaseTickets < BaseMutation
    description "Purchase tickets for an event"

    # Input fields
    argument :event_id, ID, required: true
    argument :customer_email, String, required: true
    argument :customer_name, String, required: true
    argument :quantity, Integer, required: true
    argument :idempotency_key, String, required: false,
      description: "Unique key to prevent duplicate purchases"
    # Return fields
    field :purchase, Types::PurchaseType, null: true
    field :errors, [String], null: false

    # ============================================================
    # FEATURE 2: Ticket Purchase with Availability
    # ============================================================
    # TODO: Implement this mutation to handle ticket purchases
    # Requirements:
    # - Check if enough tickets are available before purchase
    # - Update the event's available_tickets atomically
    # - Handle the race condition when multiple users buy simultaneously
    # - Return appropriate errors if purchase fails
    #
    # Critical Questions to Consider:
    # - What happens if 2 users try to buy the last ticket at the same time?
    # - Should you use MongoDB transactions?
    # - Can you use atomic operators like $inc?
    # - How do you ensure data consistency?
    
    def resolve(event_id:, customer_email:, customer_name:, quantity:)
      # Validate quantity
      if quantity <= 0
        return { purchase: nil, errors: ["Quantity must be greater than 0"] }
      end

      event = Event.find(event_id)

      # Start a transaction to ensure atomicity
      purchase = nil
      event.with_session do |session|
        session.start_transaction

        # Use find_and_modify to atomically check and update available tickets
        updated_event = Event.collection.find_one_and_update(
          { 
            _id: event.id,
            available_tickets: { "$gte" => quantity } 
          },
          { 
            "$inc" => { available_tickets: -quantity } 
          },
          return_document: :after,
          session: session
        )

        unless updated_event
          session.abort_transaction
          return { 
            purchase: nil, 
            errors: ["Not enough tickets available"] 
          }
        end

        # Create the purchase record
        purchase = Purchase.new(
          event: event,
          customer_email: customer_email,
          customer_name: customer_name,
          quantity: quantity,
          total_price: quantity * event.price
        )

        unless purchase.save
          session.abort_transaction
          return { 
            purchase: nil, 
            errors: purchase.errors.full_messages 
          }
        end

        session.commit_transaction
      end

      { purchase: purchase, errors: [] }
    rescue Mongoid::Errors::DocumentNotFound
      { purchase: nil, errors: ["Event not found"] }
    rescue => e
      Rails.logger.error("Purchase failed: #{e.message}")
      { purchase: nil, errors: ["Failed to process purchase"] }
    end
  end
end
