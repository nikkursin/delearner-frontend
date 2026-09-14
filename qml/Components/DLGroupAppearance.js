.pragma library

// Stable account-data keys; glyph rendering is local to each platform.
var icons = [
    {key: "default", glyph: "▱", label: "Folder"},
    {key: "notebook", glyph: "📝", label: "Notebook"},
    {key: "home", glyph: "⌂", label: "Home"},
    {key: "travel", glyph: "✈", label: "Travel"},
    {key: "brain", glyph: "🧠", label: "Learning"},
    {key: "fitness", glyph: "🏋", label: "Fitness"},
    {key: "diamond", glyph: "◇", label: "Diamond"},
    {key: "world", glyph: "🌐", label: "World"},
    {key: "mountain", glyph: "⛰", label: "Mountain"},
    {key: "rocket", glyph: "🚀", label: "Rocket"},
    {key: "pin", glyph: "📌", label: "Pin"},
    {key: "tools", glyph: "⚒", label: "Tools"},
    {key: "mask", glyph: "🎭", label: "Theatre"},
    {key: "skull", glyph: "💀", label: "Skull"},
    {key: "truck", glyph: "🚚", label: "Truck"},
    {key: "shirt", glyph: "👕", label: "Clothes"},
    {key: "receipt", glyph: "🧾", label: "Receipt"},
    {key: "paperclip", glyph: "📎", label: "Paperclip"},
    {key: "school", glyph: "🏫", label: "School"},
    {key: "train", glyph: "🚆", label: "Train"}
]
var colors = ["#dd1800", "#c70b62", "#b800ff", "#6000e8", "#0096ed", "#00b4ce", "#00bda5",
              "#00ca50", "#80b208", "#ace900", "#ffda00", "#ffaf00", "#ff7300", "#ec2400"]
function glyph(key) {
    for (var i = 0; i < icons.length; ++i)
        if (icons[i].key === key) return icons[i].glyph
    return icons[0].glyph
}
function color(group) { return group.color_hex || "#999999" }
