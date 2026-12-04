# frozen_string_literal: true

class CommentsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_comment, except: [ :create ]
  before_action :user_can_manage?, except: [ :create ]

  def create
    entity_class = resolve_entity_class(params[:comment][:entity_type])
    if entity_class.nil?
      head :unprocessable_content
      return
    end

    @entity = entity_class.find(params[:comment][:entity_id])

    @comment = Comment.create!(
      content: params[:comment][:content],
      entity: @entity,
      user: current_user
    )

    respond_to do |format|
      format.turbo_stream
    end
  end

  def update
    @comment.update!(params.require(:comment).permit(:content))

    respond_to do |format|
      format.turbo_stream
    end
  end

  def destroy
    @entity = @comment.entity
    @comment.discard!

    flash.now[:notice] = t("comment.destroy.success")

    respond_to do |format|
      format.turbo_stream
    end
  end

  private

  def resolve_entity_class(entity_type)
    case entity_type
    when Track.name
      Track
    else
      nil
    end
  end

  def user_can_manage?
    unless current_user.admin? || current_user.id == @comment.user.id
      head :unauthorized
    end
  end

  def sanitize_comment_params
    params.require(:comment).permit(
      :content,
      :entity_type,
      :entity_id,
    )
  end

  def set_comment
    @comment = if current_user.admin?
      Comment.visible.find(params[:id])
    else
      current_user.comments.visible.find(params[:id])
    end
  end
end
