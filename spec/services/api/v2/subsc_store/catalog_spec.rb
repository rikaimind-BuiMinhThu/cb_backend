# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V2::SubscStore::Catalog do
  class FakeCatalogHttp
    attr_reader :calls

    def initialize(pages)
      @pages = pages
      @calls = []
    end

    def get(path, params = {})
      @calls << { path: path, params: params }
      key = path.to_s.delete_prefix("/")
      pages = @pages[key] || @pages[path]
      return { key => [] } if pages.blank?

      limit = params[:limit] || params["limit"]
      offset = params[:offset] || params["offset"]
      return pages.first if limit.blank?

      page_index = offset.to_i / limit.to_i
      { key => (pages[page_index] || []) }
    end
  end

  def build_items(count, start_id: 1)
    Array.new(count) { |index| { "id" => start_id + index, "name" => "item-#{start_id + index}" } }
  end

  let(:product_page_1) { build_items(100, start_id: 1) }
  let(:product_page_2) { build_items(5, start_id: 101) }
  let(:regular_page_1) { build_items(100, start_id: 201) }
  let(:regular_page_2) { build_items(3, start_id: 301) }
  let(:distribution_items) { build_items(2, start_id: 401) }
  let(:frequency_items) { build_items(4, start_id: 501) }

  let(:http) do
    FakeCatalogHttp.new(
      "products" => [product_page_1, product_page_2],
      "regular_courses" => [regular_page_1, regular_page_2],
      "distribution_courses" => [distribution_items],
      "frequencies" => [frequency_items]
    )
  end

  subject(:catalog) { described_class.new(http) }

  it "fetches every product page until a page has fewer than 100 rows" do
    expect(catalog.as_json["products"].size).to eq(105)
    expect(catalog.as_json["products"].map { |row| row["id"] }).to eq((1..105).to_a)
  end

  it "fetches every regular course page until a page has fewer than 100 rows" do
    expect(catalog.as_json["regular_courses"].size).to eq(103)
  end

  it "requests frequencies once without paging params" do
    catalog.as_json

    frequency_calls = http.calls.select { |call| call[:path] == "/frequencies" }
    expect(frequency_calls.size).to eq(1)
    expect(frequency_calls.first[:params]).to eq({})
  end
end
