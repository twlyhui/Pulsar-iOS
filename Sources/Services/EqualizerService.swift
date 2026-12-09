import AVFoundation

/// DSP configuration scaffold. The current AVAudioPlayer playback path does not
/// route audio through this node yet; do not present these gains as active EQ.
final class EqualizerService {
    let equalizer = AVAudioUnitEQ(numberOfBands: 5)
    let frequencies: [Float] = [60, 230, 910, 3600, 14000]

    init() {
        for (index, band) in equalizer.bands.enumerated() {
            band.filterType = .parametric
            band.frequency = frequencies[index]
            band.bandwidth = 1
            band.gain = 0
            band.bypass = false
        }
    }

    func setGain(_ gain: Float, band index: Int) {
        guard equalizer.bands.indices.contains(index) else { return }
        equalizer.bands[index].gain = min(12, max(-12, gain))
    }
}
