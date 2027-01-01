# What people wrote on the contact page, newest first. Answer by email, then delete.
class Admin::MessagesController < Admin::BaseController
  def index
    Message.delete_old
    @messages = Message.order(created_at: :desc)
  end

  def destroy
    Message.find(params[:id]).destroy!
    redirect_to admin_messages_path, notice: "Deleted.", status: :see_other
  end
end
