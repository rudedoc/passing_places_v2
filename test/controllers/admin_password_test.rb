require "test_helper"

# On the server the admin pages ask for a password; the public pages never do.
class AdminPasswordTest < ActionDispatch::IntegrationTest
  teardown { ENV.delete("ADMIN_PASSWORD") }

  def as(name, password) = { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(name, password) }

  def on_the_server
    Rails.env = "production"
    yield
  ensure
    Rails.env = "test"
  end

  test "asks for the password on every admin page, to read or to mark" do
    ENV["ADMIN_PASSWORD"] = "sesame"
    story = create_story(passage: create_passage(book: create_book), title: "The yew", place_name: nil)
    [ admin_root_path, admin_map_path, admin_story_path(story), admin_reviews_path ].each do |path|
      get path
      assert_response :unauthorized, path
    end
    patch admin_review_path(story), params: { verdict: "down" }
    assert_response :unauthorized

    get admin_root_path, headers: as("admin", "wrong")
    assert_response :unauthorized
    get admin_root_path, headers: as("mark", "sesame")
    assert_response :unauthorized
    get admin_root_path, headers: as("admin", "sesame")
    assert_response :success
    get books_path
    assert_response :success
  end

  test "on the server with no password set nobody gets in" do
    on_the_server { get admin_root_path, headers: as("admin", "") }
    assert_response :unauthorized
  end

  test "every admin controller asks" do
    Rails.root.glob("app/controllers/admin/*_controller.rb").each do |file|
      controller = "Admin::#{file.basename(".rb").to_s.camelize}".constantize
      assert_operator controller, :<=, Admin::BaseController
    end
  end

  test "www is sent to the bare domain" do
    get "https://www.passingplaces.app/books?sort=title"
    assert_response :moved_permanently
    assert_redirected_to "https://passingplaces.app/books?sort=title"
  end
end
