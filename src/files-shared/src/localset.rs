use tokio::task::LocalSet;
use files_shim::cell::RoCell;

pub static LOCAL_SET: RoCell<LocalSet> = RoCell::new();
