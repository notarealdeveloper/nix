conky.config = {
    alignment = '@alignment@',
    gap_x = @gapX@,
    gap_y = tonumber(os.getenv('WNIX_CONKY_GAP_Y')),
    maximum_width = @width@,
    update_interval = @interval@,
    output_backend = os.getenv('WNIX_CONKY_BACKEND'),
    background = false,
    own_window = true,
    own_window_type = 'desktop',
    own_window_class = 'Conky',
    own_window_color = '#0000',
    double_buffer = true,
    draw_shades = false,
    draw_graph_borders = true,
    cpu_avg_samples = 2,
    net_avg_samples = 2,
    short_units = true,
    show_graph_scale = true,
    use_xft = true,
    font = 'DejaVu Sans Mono:size=11',
    default_color = 'lightblue',
};

conky.text = [=[
${if_existing ~/.face}${image ~/.face -p 0,20 -s 30x30}${endif}
${color grey}${alignc}${time %a %b %e, %l:%M %p}
${color lightblue}     ${execi 300 command -v temperature >/dev/null && temperature}
${color lightgreen}${alignr}The definition of insanity is
${color lightblue}$hr
${if_existing /sys/class/power_supply/BAT0}${battery BAT0} ${battery_bar 4 BAT0}
${endif}Memory: ${color lightgreen}${memperc}% ${membar 4}
${color}CPU: ${color lightgreen}${cpu}% ${alignr}${freq_g} GHz
${color}${cpugraph 25,0 afccde e60000 -t}
Disk reads: ${diskio_read} ${alignr}Disk writes: ${diskio_write}
${diskiograph_read 25,180 afccde e60000 -t} ${diskiograph_write 25,180 afccde e60000 -t}
${color}/       ${color lightgreen}${fs_used /}/${fs_size /}  ${fs_bar 4 /}
${color}Desktop ${color lightgreen}${fs_used ~/Desktop}/${fs_size ~/Desktop}  ${fs_bar 4 ~/Desktop}

${color}Public: ${color lightgreen}${execi 3600 command -v publicip >/dev/null && publicip}
${color pink}${execi 3600 command -v geoip >/dev/null && geoip --city}
]=];

local device = os.getenv('WNIX_CONKY_NETDEV') or ''
if device:match('^[%w_.-]+$') then
    conky.text = conky.text .. ([=[
${color lightblue}* NETDEV ${addr NETDEV}
${upspeedgraph NETDEV 25,180 afccde e60000 -t} ${downspeedgraph NETDEV 25,180 afccde e60000 -t}
]=]):gsub('NETDEV', function() return device end)
end

conky.text = conky.text .. [=[
${color}Top Processes       CPU%   MEM%
${color lightgrey} ${top name 1} ${top cpu 1} ${top mem 1}
${color lightgrey} ${top name 2} ${top cpu 2} ${top mem 2}
${color lightgrey} ${top name 3} ${top cpu 3} ${top mem 3}
${color lightgrey} ${top name 4} ${top cpu 4} ${top mem 4}
]=];
