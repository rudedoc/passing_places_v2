# The contact page. A note is kept, not mailed, and read at /admin/messages. A field people
# cannot see and a box to tick (Captcha) keep bots out, and a sender may write five times an hour.
class ContactsController < ApplicationController
  rate_limit to: 5, within: 1.hour, only: :create, with: -> { redirect_to contact_path(busy: 1) }
  before_action -> { Message.delete_old } # on every visit, so that the privacy page's year holds

  def new
    @message = Message.new
  end

  def create
    return redirect_to contact_path(sent: 1) if params[:website].present?

    @message = Message.new(params.require(:message).permit(:name, :email, :body))
    if @message.valid? && !Captcha.solved?(params[:captcha], params[:captcha_number])
      @message.errors.add(:base, "Please tick the box that says you are not a robot")
    end
    return render :new, status: :unprocessable_content if @message.errors.any?

    @message.save!
    redirect_to contact_path(sent: 1)
  end
end
