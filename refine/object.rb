#frozen_string_literal: true
#Author: Jason.liu, Contact: jminfo@126.com

class Object

  def time_marked
    @time_marked
  end

  def time_marked!
    @time_marked = Time.current.to_f
    self
  end

  def time_elapsed
    time_marked && (Time.current.to_f - time_marked).round(4) || -1
  end

  def time_elapsed!(obj = self)
    merge! time_elapsed: obj.time_elapsed
  end

end
