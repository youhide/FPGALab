//! Input/ack progress policy, separate from transport activity. Time is
//! maintained by the owning session, not by packet handling.
use rust_netplay::Receipt;

pub fn made_progress(receipt: Receipt, previous_ack: u32, next_ack: u32) -> bool {
    if next_ack < previous_ack || matches!(receipt, Receipt::Invalid | Receipt::Conflict) {
        return false;
    }
    matches!(receipt, Receipt::New { .. }) || next_ack > previous_ack
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn admitted_input_counts_without_ack_change() {
        assert!(made_progress(Receipt::New { correction: None }, 2, 2));
        assert!(made_progress(
            Receipt::New {
                correction: Some((2, 1))
            },
            2,
            2
        ));
    }
    #[test]
    fn same_ack_replay_is_not_progress() {
        for receipt in [Receipt::Duplicate, Receipt::AckOnly, Receipt::StaleOrFuture] {
            assert!(!made_progress(receipt, 7, 7));
            assert!(made_progress(receipt, 7, 8));
            assert!(!made_progress(receipt, 7, 6));
        }
    }
    #[test]
    fn conflicting_or_invalid_never_counts() {
        for receipt in [Receipt::Invalid, Receipt::Conflict] {
            assert!(!made_progress(receipt, 7, 8));
        }
    }
}
