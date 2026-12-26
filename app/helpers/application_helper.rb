module ApplicationHelper
  def nik0tin_name(upcase: false)
    prefix = upcase ? "NIK" : "Nik"
    suffix = upcase ? "TIN" : "tin"

    safe_join([
      prefix,
      content_tag(:span, "0", class: "computer-zero"),
      suffix
    ])
  end
end
