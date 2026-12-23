conky.config = {
    alignment = '@alignment@',
    gap_x = @gapX@,
    gap_y = tonumber(os.getenv('WNIX_CONKY_GAP_Y')),
    minimum_width = @width@,
    maximum_width = @width@,
    update_interval = @interval@,
    output_backend = os.getenv('WNIX_CONKY_BACKEND'),
    background = false,
    own_window = true,
    own_window_type = 'desktop',
    own_window_class = 'Conky',
    own_window_color = '#ff020714',  -- opaque navy sampled from the wallpaper (ARGB)
    border_inner_margin = 15,
    double_buffer = true,
    draw_shades = false,
    draw_graph_borders = true,
    cpu_avg_samples = 2,
    net_avg_samples = 2,
    short_units = true,
    show_graph_scale = true,
    use_xft = true,
    font = 'DejaVu Sans Mono:size=11',
    default_color = '#fff7e6',
    color1 = 'ffda90',  -- readings
    color2 = 'bfe4cb',  -- secondary text
    color3 = '84ab98',  -- rules and graph frames
};

local doge = os.getenv('HOME') .. '/.local/share/conky/doge.jpg'
local portrait_height = 44
local portrait_width = portrait_height * 3 / 2
local portrait = string.format('${if_existing %s}${image %s -p %d,0 -s %dx%d}${endif}',
    doge, doge, conky.config.maximum_width - portrait_width, portrait_width, portrait_height)

conky.text = portrait .. ([=[
${if_existing ~/.face}${image ~/.face -p 0,5 -s 30x30}${endif}${color}${font DejaVu Sans Mono:bold:size=12}${alignc}${time %a %b %e, %l:%M %p}${font}
${color}     ${execi 300 command -v temperature >/dev/null && temperature}
${color2}${alignc}The definition of sanity is.
${color3}$hr
${color}${if_existing /sys/class/power_supply/BAT0}${if_existing /sys/class/power_supply/BAT0/status Discharging}${battery BAT0}${else}Charging: ${color1}${battery_percent BAT0}%${endif} ${battery_bar 4 BAT0}
${endif}${color}Memory: ${color1}${memperc}% ${membar 4}
${color}CPU: ${color1}${cpu}% ${alignr}${freq_g} GHz
${color3}${cpugraph 25,0 a6dac1 ffb35e -t}
${color}Disk reads: ${diskio_read} ${alignr}Disk writes: ${diskio_write}
${color3}${diskiograph_read 25,180 a6dac1 ffb35e -t} ${diskiograph_write 25,180 a6dac1 ffb35e -t}
${color}/       ${color1}${fs_used /}/${fs_size /}  ${fs_bar 4 /}
${color}Desktop ${color1}${fs_used ~/Desktop}/${fs_size ~/Desktop}  ${fs_bar 4 ~/Desktop}

${color}Public: ${color1}${font DejaVu Sans Mono:size=9}${execi 3600 command -v publicip >/dev/null && publicip}${font}
${color2}${execi 3600 command -v geoip >/dev/null && geoip --city}
]=]):gsub('~/', function() return os.getenv('HOME') .. '/' end)

local device = os.getenv('WNIX_CONKY_NETDEV') or ''
if device:match('^[%w_.-]+$') then
    conky.text = conky.text .. ([=[
${color}* NETDEV ${addr NETDEV}
${color3}${upspeedgraph NETDEV 25,180 a6dac1 ffb35e -t} ${downspeedgraph NETDEV 25,180 a6dac1 ffb35e -t}
]=]):gsub('NETDEV', function() return device end)
end

conky.text = conky.text .. [=[
${color}Top Processes       CPU%   MEM%
${color2} ${top name 1} ${top cpu 1} ${top mem 1}
${color2} ${top name 2} ${top cpu 2} ${top mem 2}
${color2} ${top name 3} ${top cpu 3} ${top mem 3}
${color2} ${top name 4} ${top cpu 4} ${top mem 4}
]=];
