require "test_helper"

# How the phone names a book: a title short enough to take in, who wrote it, when it was published.
class BookTest < ActiveSupport::TestCase
  def credit(title, author, year) = Book.new(title:, author:, published_year: year).spoken_credit

  test "cuts a title to what a listener can take in, but not inside a name" do
    { "The battle of the Boyne, together with an account based on French and other unpublished records of the war in Ireland" => "The battle of the Boyne",
      "The Life of James, Duke of Ormond, vol. II" => "The Life of James, Duke of Ormond",
      "Tour in England, Ireland, and France, in the Years 1826, 1827, 1828 and 1829" => "Tour in England, Ireland, and France",
      "The diocese of Meath : ancient and modern, vol. 3" => "The diocese of Meath",
      "The Beauties of the Boyne, and its Tributary, the Blackwater" => "The Beauties of the Boyne",
      "A Contemporary History of Affairs in Ireland, from 1641 to 1652, vol. I, part II" => "A Contemporary History of Affairs in Ireland",
      "An historical guide to ancient and modern Dublin. : Illustrated by engravings" => "An historical guide to ancient and modern Dublin",
      "Muiredach, abbot of Monasterboice, 890-923 A.D.: his life and surroundings" => "Muiredach, abbot of Monasterboice, 890-923 A.D.",
      "Dublin and Wicklow (Hand-books for Ireland)" => "Dublin and Wicklow",
      "Mellifont Abbey, Co. Louth: Its Ruins and Associations" => "Mellifont Abbey, County Louth" }.each do |title, said|
      assert_equal said, Book.new(title:).spoken_title
    end
  end

  test "names the author or editor and the year when they are known" do
    assert_equal "From History of Enniscorthy, by W. H. Grattan Flood, published in 1898:", credit("History of Enniscorthy", "W. H. Grattan Flood", 1898)
    assert_equal "From History of Dublin, edited by John T. Gilbert, published in 1903:", credit("History of Dublin", "John T. Gilbert (ed.)", 1903)
    assert_equal "From In Wicklow and West Kerry, by J. M. Synge:", credit("In Wicklow and West Kerry", "J. M. Synge", nil)
    assert_equal "From Mellifont Abbey, published in 1897:", credit("Mellifont Abbey", "Anonymous", 1897)
    assert_equal "From New Grange:", credit("New Grange", nil, nil)
  end
end
