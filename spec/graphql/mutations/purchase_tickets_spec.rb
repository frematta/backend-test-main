require 'rails_helper'

RSpec.describe 'PurchaseTickets Mutation', type: :request do
  describe 'purchaseTickets mutation' do
    let(:event) { create(:event, available_tickets: 100) }

    # TODO: This test will fail until candidates implement the mutation
    # This is intentional - it shows candidates what they need to implement

    it 'successfully purchases tickets' do
      mutation = <<~GQL
        mutation {
          purchaseTickets(input: {
            eventId: "#{event.id}",
            customerEmail: "test@example.com",
            customerName: "John Doe",
            quantity: 2
          }) {
            purchase {
              id
              quantity
              customerEmail
            }
            errors
          }
        }
      GQL

      post '/graphql', params: { query: mutation }

      json = JSON.parse(response.body)
      data = json['data']['purchaseTickets']

      expect(data['errors']).to be_empty
      expect(data['purchase']).not_to be_nil
      expect(data['purchase']['quantity']).to eq(2)
      expect(data['purchase']['customerEmail']).to eq('test@example.com')

      # Verify tickets were decremented
      event.reload
      expect(event.available_tickets).to eq(98)
    end

    it 'returns error when not enough tickets available' do
      mutation = <<~GQL
        mutation {
          purchaseTickets(input: {
            eventId: "#{event.id}",
            customerEmail: "test@example.com",
            customerName: "John Doe",
            quantity: 101
          }) {
            purchase {
              id
            }
            errors
          }
        }
      GQL

      post '/graphql', params: { query: mutation }

      json = JSON.parse(response.body)
      data = json['data']['purchaseTickets']

      expect(data['purchase']).to be_nil
      expect(data['errors']).not_to be_empty
    end

    # TODO: Candidates MUST add this critical test:
    # Test concurrent purchases (race condition)
    # Hint: Use threads to simulate multiple simultaneous purchases
    # This is the MOST IMPORTANT test for this feature!
    it 'handles concurrent purchases correctly' do
      # Create threads that simultaneously try to purchase tickets
      # Verify that no overbooking occurs
      # This tests the race condition handling

      # Create 5 threads that all try to buy 25 tickets (total 125, but only 100 available)
      threads = []      
      mutex = Mutex.new
      success_count = 0
      error_count = 0

      5.times do |i|
        threads << Thread.new do
          mutation = <<~GQL
            mutation {
              purchaseTickets(input: {
                eventId: "#{event.id}",
                customerEmail: "user#{i}@example.com",
                customerName: "User #{i}",
                quantity: 25
              }) {
                purchase {
                  id
                  quantity
                }
                errors
              }
            }
          GQL
          
          post '/graphql', params: { query: mutation }
          
          json = JSON.parse(response.body)
          data = json['data']['purchaseTickets']
          
          mutex.synchronize do
            if data['errors'].empty?
              success_count += 1
            else
              error_count += 1
            end
          end
        end
      end
      
      threads.each(&:join)
      
      expect(success_count).to be <= 2
      expect(error_count).to be >= 3
      
      # Verify that total purchased tickets doesn't exceed available tickets
      total_purchased = Purchase.where(event: event).sum(:quantity)
      expect(total_purchased).to be <= event.capacity
    end
  end
end
