#include <torch/extension.h>

#include <cmath>
#include <cstdint>
#include <limits>
#include <stdexcept>
#include <string>
#include <tuple>
#include <utility>
#include <vector>

class EdgeGenerator {
private:
    int num_channels;
    float channel_radius;
    float time_radius;
    float time_window;
    int skip_channels;
    std::string features;

public:
    EdgeGenerator(
        int num_channels,
        float channel_radius,
        float time_radius,
        float time_window,
        int skip_channels,
        const std::string& features
    )
        : num_channels(num_channels),
          channel_radius(channel_radius),
          time_radius(time_radius),
          time_window(time_window),
          skip_channels(skip_channels),
          features(features)
    {
        TORCH_CHECK(
            num_channels > 0,
            "num_channels must be greater than zero."
        );

        TORCH_CHECK(
            channel_radius > 0.0f,
            "channel_radius must be greater than zero."
        );

        TORCH_CHECK(
            time_radius > 0.0f,
            "time_radius must be greater than zero."
        );

        TORCH_CHECK(
            time_window > 0.0f,
            "time_window must be greater than zero."
        );

        TORCH_CHECK(
            skip_channels > 0,
            "skip_channels must be greater than zero."
        );

        TORCH_CHECK(
            features == "global",
            "This implementation supports features='global' only."
        );
    }

    std::tuple<torch::Tensor, torch::Tensor> generate_edges(
        torch::Tensor times,
        torch::Tensor channels
    ) {
        // --------------------------------------------------
        // 1. Validate input tensors
        // --------------------------------------------------

        TORCH_CHECK(
            times.device().is_cpu(),
            "times must be a CPU tensor."
        );

        TORCH_CHECK(
            channels.device().is_cpu(),
            "channels must be a CPU tensor."
        );

        TORCH_CHECK(
            times.scalar_type() == torch::kFloat32,
            "times must have dtype torch.float32."
        );

        TORCH_CHECK(
            channels.scalar_type() == torch::kFloat32,
            "channels must have dtype torch.float32."
        );

        TORCH_CHECK(
            times.dim() == 1,
            "times must be a 1-D tensor."
        );

        TORCH_CHECK(
            channels.dim() == 1,
            "channels must be a 1-D tensor."
        );

        TORCH_CHECK(
            times.size(0) == channels.size(0),
            "times and channels must have the same number of elements."
        );

        // Make sure memory is contiguous before accessing data_ptr().
        times = times.contiguous();
        channels = channels.contiguous();

        const int64_t num_events = times.size(0);

        const float* times_data = times.data_ptr<float>();
        const float* channels_data = channels.data_ptr<float>();

        // --------------------------------------------------
        // 2. Prepare output storage
        // --------------------------------------------------

        std::vector<int64_t> edge_sources;
        std::vector<int64_t> edge_targets;

        // One feature row per event, with two feature values.
        std::vector<float> feature_values(
            static_cast<size_t>(num_events) * 2,
            0.0f
        );

        // Store the most recent event index for each channel.
        // -1 means that the channel has not received an event.
        std::vector<int64_t> channel_last_event(
            static_cast<size_t>(num_channels),
            -1
        );

        // --------------------------------------------------
        // 3. Process events in chronological order
        // --------------------------------------------------

        double previous_time =
            -std::numeric_limits<double>::infinity();

        for (int64_t idx = 0; idx < num_events; ++idx) {

            const double time = static_cast<double>(times_data[idx]);
            const float channel_value = channels_data[idx];

            TORCH_CHECK(
                std::isfinite(time),
                "Non-finite timestamp at event index ",
                idx
            );

            TORCH_CHECK(
                std::isfinite(channel_value),
                "Non-finite channel value at event index ",
                idx
            );

            // The dataset is expected to be time ordered.
            TORCH_CHECK(
                time >= previous_time,
                "Events must be sorted by timestamp. "
                "Order violation at event index ",
                idx
            );

            previous_time = time;

            // Match Python int(channel): truncate toward zero.
            const int channel = static_cast<int>(channel_value);

            TORCH_CHECK(
                channel >= 0 && channel < num_channels,
                "Channel out of range at event index ",
                idx,
                ". Channel = ",
                channel,
                ", valid range = [0, ",
                num_channels - 1,
                "]"
            );

            // --------------------------------------------------
            // 4. Search neighbouring channels
            // --------------------------------------------------

            const int channel_offset =
                static_cast<int>(channel_radius);

            const int first_channel = channel - channel_offset;
            const int last_channel = channel + channel_offset;

            double sum_time_difference = 0.0;
            double sum_channel_difference = 0.0;

            int neighbour_count = 0;

            for (
                int neighbour_channel = first_channel;
                neighbour_channel <= last_channel;
                neighbour_channel += skip_channels
            ) {

                // Ignore channels outside the sensor range.
                if (
                    neighbour_channel < 0 ||
                    neighbour_channel >= num_channels
                ) {
                    continue;
                }

                // Find the most recent earlier event in this channel.
                const int64_t neighbour_idx =
                    channel_last_event[
                        static_cast<size_t>(neighbour_channel)
                    ];

                // No earlier event exists in this channel.
                if (neighbour_idx < 0) {
                    continue;
                }

                const double neighbour_time =
                    static_cast<double>(times_data[neighbour_idx]);

                const float neighbour_channel_value =
                    channels_data[neighbour_idx];

                const double time_difference =
                    time - neighbour_time;

                // Only connect events within the time radius.
                if (time_difference <= time_radius) {

                    // Edge direction: previous event -> current event.
                    edge_sources.push_back(neighbour_idx);
                    edge_targets.push_back(idx);

                    sum_time_difference += time_difference;

                    sum_channel_difference +=
                        std::abs(
                            channel_value - neighbour_channel_value
                        );

                    ++neighbour_count;
                }
            }

            // --------------------------------------------------
            // 5. Calculate global event features
            // --------------------------------------------------

            if (neighbour_count > 0) {

                const double mean_time =
                    sum_time_difference /
                    static_cast<double>(neighbour_count);

                const double mean_channel =
                    sum_channel_difference /
                    static_cast<double>(neighbour_count);

                // Match Python's round-to-nearest-even behaviour.
                const double rounded_mean_time =
                    std::nearbyint(mean_time + 1.0e-6);

                const double rounded_mean_channel =
                    std::nearbyint(mean_channel + 1.0e-6);

                // Convert to float only when storing the final features.
                feature_values[
                    static_cast<size_t>(idx) * 2
                ] = static_cast<float>(
                    rounded_mean_time / static_cast<double>(time_radius)
                );

                feature_values[
                    static_cast<size_t>(idx) * 2 + 1
                ] = static_cast<float>(
                    rounded_mean_channel / static_cast<double>(channel_radius)
                );
            }

            // --------------------------------------------------
            // 6. Update the most recent event for this channel
            // --------------------------------------------------

            channel_last_event[
                static_cast<size_t>(channel)
            ] = idx;
        }

        // --------------------------------------------------
        // 7. Convert edge vectors into PyTorch tensors
        // --------------------------------------------------

        const int64_t num_edges =
            static_cast<int64_t>(edge_sources.size());

        // PyTorch Geometric expects edge_index with shape [2, E]
        // and dtype torch.int64.
        torch::Tensor edge_index =
            torch::empty(
                {2, num_edges},
                torch::TensorOptions().dtype(torch::kInt64)
            );

        if (num_edges > 0) {

            int64_t* edge_index_data =
                edge_index.data_ptr<int64_t>();

            for (int64_t i = 0; i < num_edges; ++i) {
                edge_index_data[i] = edge_sources[
                    static_cast<size_t>(i)
                ];

                edge_index_data[num_edges + i] = edge_targets[
                    static_cast<size_t>(i)
                ];
            }
        }

        // --------------------------------------------------
        // 8. Convert feature vector into a [N, 2] tensor
        // --------------------------------------------------

        torch::Tensor event_features =
            torch::empty(
                {num_events, 2},
                torch::TensorOptions().dtype(torch::kFloat32)
            );

        if (num_events > 0) {

            float* output_data =
                event_features.data_ptr<float>();

            for (
                int64_t i = 0;
                i < num_events * 2;
                ++i
            ) {
                output_data[i] = feature_values[
                    static_cast<size_t>(i)
                ];
            }
        }

        return std::make_tuple(edge_index, event_features);
    }
};


// --------------------------------------------------
// Python bindings
// --------------------------------------------------

PYBIND11_MODULE(TORCH_EXTENSION_NAME, m) {

    pybind11::class_<EdgeGenerator>(m, "EdgeGenerator")

        .def(
            pybind11::init<
                int,
                float,
                float,
                float,
                int,
                const std::string&
            >(),
            pybind11::arg("num_channels"),
            pybind11::arg("channel_radius"),
            pybind11::arg("time_radius"),
            pybind11::arg("time_window"),
            pybind11::arg("skip_channels"),
            pybind11::arg("features")
        )

        .def(
            "generate_edges",
            &EdgeGenerator::generate_edges,
            pybind11::arg("times"),
            pybind11::arg("channels")
        );
}