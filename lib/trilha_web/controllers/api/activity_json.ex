defmodule TrilhaWeb.Api.ActivityJSON do
  def show(%{activity: activity}), do: %{data: data(activity)}

  def data(activity),
    do: %{
      id: activity.id,
      project_id: activity.project_id,
      actor_name: activity.actor_name,
      actor_type: activity.actor_type,
      event: activity.event,
      title: activity.title,
      description: activity.description,
      source: activity.source,
      source_event_id: activity.source_event_id,
      subject_type: activity.subject_type,
      subject_id: activity.subject_id,
      metadata: activity.metadata,
      occurred_at: activity.occurred_at
    }
end
