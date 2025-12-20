require 'rails_helper'

RSpec.describe 'Events Query', type: :request do
  describe 'events query' do
    # TODO: This test will fail until candidates implement the query
    # This is intentional - it shows candidates what they need to implement

    it 'returns a list of events' do
      # Create test data
      create_list(:event, 5)

      query = <<~GQL
        query($filters: EventFilterInput) {
          events(first: 10, filters: $filters) {
            edges {
              node {
                id
                name
                city
                category
              }
            }
          }
        }
      GQL

      post '/graphql', params: { query: query }
      puts "RESPONSE BODY: #{response.body}"
      json = JSON.parse(response.body)
      data = json['data']['events']['edges']

      expect(data.length).to eq(5)
    end

    it 'filters events by category' do
      create(:event, category: 'concert')
      create(:event, category: 'sports')

      query = <<~GQL
        query {
          events(first: 10, filters: { category: "concert" }) {
            edges {
              node {
                id
                category
              }
            }
          }
        }
      GQL

      post '/graphql', params: { query: query }

      json = JSON.parse(response.body)
      edges = json['data']['events']['edges']
      nodes = edges.map { |e| e['node'] }

      expect(nodes.length).to eq(1)
      expect(nodes.first['category']).to eq('concert')
    end

    # TODO: Candidates should add more tests:
    # - Test pagination
    # - Test date range filtering
    # - Test city filtering
    # - Test performance with large datasets
  end
end
