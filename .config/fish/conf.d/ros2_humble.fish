# ROS 2 Humble auto-setup (only active inside the ros2-humble Distrobox container)
if test -f /opt/ros/humble/setup.bash
    set -gx QT_QPA_PLATFORM xcb

    function ros2_source --description "Source ROS 2 Humble and ~/ros2_ws in Fish"
        for line in (bash -c '
            source /opt/ros/humble/setup.bash
            [ -f "$HOME/ros2_ws/install/setup.bash" ] && source "$HOME/ros2_ws/install/setup.bash"
            env -0
        ' | string split0)
            set -l kv (string split -m 1 '=' -- $line)
            if test (count $kv) -eq 2
                switch $kv[1]
                    case 'ROS_*' 'AMENT_*' 'COLCON_*' 'PYTHONPATH' 'LD_LIBRARY_PATH' 'CMAKE_PREFIX_PATH' 'PKG_CONFIG_PATH' 'GAZEBO_*' 'IGN_*' 'GZ_*' 'RMW_*'
                        set -gx $kv[1] $kv[2]
                    case 'PATH'
                        set -gx PATH (string split ':' -- $kv[2])
                end
            end
        end
    end

    ros2_source
end
