class PagesController < ApplicationController
  def home
    render inertia: 'Home', props: {
      message: 'Rails 8 + Vite + Inertia + React + Tailwind'
    }
  end

  def voice
    render inertia: 'Voice'
  end
end
