require "test_helper"

# The contact page keeps a note to be read on the admin pages; privacy and terms stand beside it.
class ContactTest < ActionDispatch::IntegrationTest
  NOTE = { name: "Brigid", email: "brigid@example.com", body: "The castle at Trim is on the wrong bank." }.freeze

  test "a note is kept, read on the admin page, and deleted" do
    get contact_path
    assert_select "form[action=?] textarea", contact_path
    post contact_path, params: { message: NOTE }
    assert_redirected_to contact_path(sent: 1)
    follow_redirect!
    assert_includes response.body, "Your message is in"

    get admin_messages_path
    assert_includes response.body, NOTE[:body]
    assert_select "a[href=?]", "mailto:brigid@example.com"
    delete admin_message_path(Message.last)
    assert_equal 0, Message.count
  end

  test "a note with no address or too short is asked for again, and a bot's is dropped" do
    post contact_path, params: { message: NOTE.merge(email: "nowhere", body: "Hi") }
    assert_response :unprocessable_content
    assert_select "[role=alert] div", 2
    assert_select "input[value=Brigid]"
    post contact_path, params: { message: NOTE, website: "http://spam.example" }
    assert_redirected_to contact_path(sent: 1)
    assert_equal 0, Message.count
  end

  test "a note is deleted after a year, kept out of the logs, and left alone by bin/push-data" do
    old = Message.create!(**NOTE, created_at: 13.months.ago)
    recent = Message.create!(**NOTE, created_at: 11.months.ago)
    get contact_path
    assert_equal [ recent ], Message.all.to_a, "not #{old.id}"

    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    assert_equal({ "message" => "[FILTERED]" }, filter.filter("message" => NOTE.stringify_keys))
    assert_match(/^KEPT=\(journeys messages /, Rails.root.join("bin/push-data").read)
  end

  test "the public pages may be listed by search engines, and the admin pages may not" do
    [ root_path, books_path, funnel_path, privacy_path, terms_path, contact_path ].each do |path|
      get path
      assert_response :success, path
      assert_select "meta[name=robots]", false, path
      [ privacy_path, terms_path, contact_path ].each { |link| assert_select "footer a[href=?]", link }
    end
    get admin_root_path
    assert_select "meta[name=robots][content*=noindex]"
  end
end
