class ProfilesController < ApplicationController
  def show
    render Views::Profiles::Show.new(user: Current.user)
  end

  def edit
    render Views::Profiles::Edit.new(user: Current.user)
  end

  def update
    if Current.user.update(profile_params)
      redirect_to profile_path, notice: t(".success")
    else
      render Views::Profiles::Edit.new(user: Current.user), status: :unprocessable_entity
    end
  end

  private

  # The demo account is shared by every visitor: its study plan can be edited (and is
  # reset nightly), but not its name, the one free-text field the next visitor would see.
  def profile_params
    permitted = %i[ major enrolled_year enrolled_semester expected_graduation_year credits_goal_per_year thesis_completed ]
    permitted << :name unless Current.user.demo?
    params.require(:user).permit(*permitted)
  end
end
