RSpec.shared_examples "an Api::V2::Result" do
  it "is an Api::V2::Result without a code key" do
    expect(result).to be_a(Api::V2::Result)
    if result.body.is_a?(Hash)
      expect(result.body).not_to have_key(:code)
      expect(result.body).not_to have_key("code")
    end
  end
end
