module Api
  module V2
    module PushMessages
      class Schedule
        def self.run_schedule_job(push_message)
          schedule = DynamicSchedule.find_by(reference_id: push_message.id, job_type: :push_message)
          if schedule.present?
            if push_message.subscribe_status == "unsubscribe"
              schedule.update!(status: :inactive)
              Sidekiq.remove_schedule(schedule.name)
            elsif push_message.subscribe_status == "subscribe"
              schedule.update!(status: :active)
              Sidekiq.set_schedule(schedule.name, {
                class: schedule.class_name,
                cron: schedule.cron.to_s,
                queue: schedule.priority,
                args: schedule.args
              })
            end
          elsif push_message.subscribe_status == "subscribe"
            schedule = DynamicSchedule.new({
              name: "PushMessageJob-#{push_message.id}",
              class_name: "PushMessageJob",
              cron: "*/5 * * * *",
              priority: "high",
              args: push_message.id.to_s,
              status: :active,
              job_type: :push_message,
              reference_id: push_message.id
            })
            schedule.save!
            Sidekiq.set_schedule(schedule.name, {
              class: schedule.class_name,
              cron: schedule.cron.to_s,
              queue: schedule.priority,
              args: schedule.args
            })
          end
          Sidekiq::Scheduler.reload_schedule!
        end

        def subscribe(push_message)
          ActiveRecord::Base.transaction do
            push_message.update!(subscribe_status: :subscribe)
            self.class.run_schedule_job(push_message)
          end
          Api::V2::Result.ok({ code: 1, message: push_message.subscribe_status })
        rescue StandardError => e
          log_error(e)
          Api::V2::Result.ok({ code: 2, message: e })
        end

        def unsubscribe(push_message)
          ActiveRecord::Base.transaction do
            push_message.update!(subscribe_status: :unsubscribe)
            self.class.run_schedule_job(push_message)
          end
          Api::V2::Result.ok({ code: 1, message: push_message.subscribe_status })
        rescue StandardError => e
          log_error(e)
          Api::V2::Result.ok({ code: 2, message: e })
        end

        private

        def log_error(error)
          Rails.logger.error(error)
          error.backtrace.each do |line|
            Rails.logger.error(line)
          end
        end
      end
    end
  end
end