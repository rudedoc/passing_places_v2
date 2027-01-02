# The phone's API. A journey is started (or picked up again, by the same id), the phone
# reports where it is and is told a story or why the road is quiet (Encounter), and the
# journey is finished. Nobody signs in: what it tells is what the public pages show, and
# where the phone has been is not kept.
module Api
  module V1
    class JourneysController < ActionController::API
      before_action :find_journey, only: %i[observations finish]
      rescue_from ActiveRecord::RecordInvalid, ActionController::ParameterMissing, ArgumentError, TypeError do |error|
        render json: { error: "invalid", detail: error.message }, status: :unprocessable_content
      end

      def create
        journey = Journey.create_with(started_at: Time.iso8601(params.require(:started_at))).find_or_create_by!(client_id: params.require(:id))
        render json: summary(journey)
      rescue ActiveRecord::RecordNotUnique
        retry
      end

      def observations
        return render(json: { error: "journey_finished" }, status: :conflict) if @journey.finished?

        sequence = Integer(params.require(:sequence))
        return render(json: answer(sequence, reason: "replayed")) if sequence <= @journey.last_sequence

        observed = params.require(:observation).permit(:measured_at, :latitude, :longitude, :accuracy_m, :speed_mps, :course_deg)
        decision = Encounter.new(latitude: Float(observed.require(:latitude)), longitude: Float(observed.require(:longitude)),
                                 accuracy: observed[:accuracy_m].to_f, speed: observed[:speed_mps], course: observed[:course_deg],
                                 measured_at: Time.iso8601(observed.require(:measured_at)), journey: @journey).decide
        told = decision.story ? { story_ids: @journey.story_ids + [ decision.story.id ], quiet_until: Encounter.quiet_after(decision.text, seconds: recording(decision)&.seconds) } : {}
        @journey.update!(last_sequence: sequence, **told)
        render json: answer(sequence, decision:)
      end

      def finish
        @journey.update!(finished_at: Time.current, finish_reason: params[:reason].to_s.first(40).presence) unless @journey.finished?
        render json: summary(@journey)
      end

      private

      def find_journey
        @journey = Journey.find_by(client_id: params[:id])
        render json: { error: "not_found" }, status: :not_found unless @journey
      end

      def summary(journey) = { id: journey.client_id, status: journey.status, last_sequence: journey.last_sequence, stories_told: journey.story_ids.size }

      def answer(sequence, decision: nil, reason: nil)
        story = decision&.story
        return { journey_id: @journey.client_id, sequence:, action: "wait", reason: reason || decision.reason } unless story

        { journey_id: @journey.client_id, sequence:, action: "play", story: told(decision) }
      end

      # What the phone shows and does not say: who wrote the book, the place's Irish name, as on
      # the road signs, and the public pages, for reading when stopped.
      def about(story, place)
        { author: story.book.author.presence, place_ga: (place.name_ga.presence unless place.name_ga == place.name),
          story_url: story_url(story), place_url: place_url(place.logainm_id), more_here: Story.published.at(place.logainm_id).count - 1 }
      end

      # The voice's reading of the very words sent, if there is one: the phone plays it in
      # place of saying them itself, and says them when it cannot get it in time.
      def recording(decision) = decision.story.recording&.then { |recording| recording if recording.says?(decision.text) }

      def told(decision)
        story, spot, place, now = decision.story, decision.candidate.spot, decision.story.choice.place, Time.current
        { id: "#{@journey.client_id}:#{story.id}", story_id: story.id, title: story.title,
          place: [ (spot.label.upcase_first if spot.is_a?(Landmark)), place.name, (place.county unless place.category == "county") ].compact.uniq.join(", "),
          source: ApplicationController.helpers.short_title(story.book), year: story.book.published_year, text: decision.text,
          **about(story, place),
          location: { claim: spot.radius.zero? ? "exact" : "approximate", latitude: spot.latitude.to_f, longitude: spot.longitude.to_f, radius_m: spot.radius },
          placing: { lead_in: nil, relation: decision.relation, side: nil, # neither is said
                     measured: { distance_m: decision.candidate.metres.round, relative_bearing_deg: decision.candidate.bearing&.round(1), lateral_m: nil } },
          recording: recording(decision)&.then { |recording| { url: "#{request.base_url}#{recording.path}", seconds: recording.seconds } },
          text_sha: Digest::SHA256.hexdigest(decision.text), version: Encounter::VERSION,
          issued_at: now.iso8601, expires_at: (now + 1.minute).iso8601, maximum_movement_m: Encounter::REACH, distance_m: decision.candidate.metres.round }
      end
    end
  end
end
