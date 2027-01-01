# The contact page. A note is kept, not mailed, and read at /admin/messages. A field people
# cannot see catches simple bots, and a sender may write five times an hour.
class ContactsController < ApplicationController
  rate_limit to: 5, within: 1.hour, only: :create, with: -> { redirect_to contact_path(busy: 1) }
  before_action -> { Message.delete_old } # on every visit, so that the privacy page's year holds

  def new
    @message = Message.new
  end

  def create
    return redirect_to contact_path(sent: 1) if params[:website].present?

    @message = Message.new(params.require(:message).permit(:name, :email, :body))
    return render :new, status: :unprocessable_content unless @message.save

    redirect_to contact_path(sent: 1)
  end
end
