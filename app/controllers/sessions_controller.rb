class SessionsController < ApplicationController
  def new
    redirect_to root_path if current_user
  end

  def create
    credentials = params.permit(:email, :password)
    user = User.authenticate_by(email: credentials[:email], password: credentials[:password])
    if user
      reset_session
      session[:user_id] = user.id
      redirect_to root_path, status: :see_other
    else
      @email = credentials[:email]
      flash.now[:alert] = "Email or password is incorrect."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to sign_in_path, status: :see_other
  end
end
