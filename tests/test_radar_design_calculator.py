import math

import pytest

from radar_design_calculator import SPEED_OF_LIGHT_MPS, calculate_design, parse_band


def test_parse_named_band_uses_geometric_center_and_wavelengths():
    frequency = parse_band("X", None, None)

    assert frequency.min_ghz == 8.0
    assert frequency.max_ghz == 12.0
    assert frequency.recommended_ghz == pytest.approx(math.sqrt(96.0))
    assert frequency.wavelength_recommended_m == pytest.approx(
        SPEED_OF_LIGHT_MPS / (frequency.recommended_ghz * 1e9)
    )


def test_calculate_design_core_constraints():
    result = calculate_design(
        band="X",
        max_detection_range_km=100,
        range_accuracy_m=10,
        angle_accuracy_deg=1,
        velocity_accuracy_mps=2,
        max_target_speed_mps=300,
    )
    intervals = {interval.name: interval for interval in result.intervals}

    assert intervals["Instantaneous bandwidth"].minimum == pytest.approx(SPEED_OF_LIGHT_MPS / 20)
    assert intervals["ADC/sample rate"].minimum == pytest.approx(SPEED_OF_LIGHT_MPS / 10)
    assert intervals["PRF for unambiguous range"].maximum == pytest.approx(SPEED_OF_LIGHT_MPS / 200_000)
    assert intervals["Single-PRF feasible interval"].minimum > intervals["Single-PRF feasible interval"].maximum
    assert result.warnings


def test_custom_frequency_range_and_power_estimate():
    result = calculate_design(
        band="customer",
        freq_min_ghz=2,
        freq_max_ghz=4,
        max_detection_range_km=50,
        range_accuracy_m=15,
        angle_accuracy_deg=2,
        velocity_accuracy_mps=1,
        snr_db=13,
        rcs_sqm=1,
        antenna_gain_db=35,
    )
    intervals = {interval.name: interval for interval in result.intervals}

    assert result.frequency.band == "customer"
    assert intervals["Peak transmit power"].minimum > 0


def test_partial_power_inputs_are_rejected():
    with pytest.raises(ValueError, match="Peak power estimate requires"):
        calculate_design(
            band="S",
            max_detection_range_km=10,
            range_accuracy_m=1,
            angle_accuracy_deg=1,
            velocity_accuracy_mps=1,
            snr_db=10,
        )
