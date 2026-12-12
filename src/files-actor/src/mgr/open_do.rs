use anyhow::Result;
use hashbrown::HashMap;
use indexmap::IndexSet;
use files_config::{FILES, opener::OpenerRule};
use files_fs::{Splatter, file::File};
use files_macro::succ;
use files_parser::mgr::OpenDoForm;
use files_proxy::{PickProxy, TasksProxy};
use files_scheduler::process::ShellOpt;
use files_shared::{data::Data, url::UrlBuf};

use crate::{Actor, Ctx};

pub struct OpenDo;

impl Actor for OpenDo {
	type Form = OpenDoForm;

	const NAME: &str = "open_do";

	fn act(cx: &mut Ctx, Self::Form { opt }: Self::Form) -> Result<Data> {
		let targets: Vec<_> = opt
			.targets
			.into_iter()
			.map(|file| {
				let mime = cx.mgr.mimetype.get(&file.url).unwrap_or_default();
				(file, mime)
			})
			.filter(|(_, m)| !m.is_empty())
			.collect();

		if targets.is_empty() {
			succ!();
		} else if !opt.interactive {
			succ!(Self::match_and_open(opt.cwd, targets));
		}

		let openers: IndexSet<_> = FILES.opener.all(FILES.open.match_common(&targets)).collect();
		if openers.is_empty() {
			succ!();
		}

		let pick = PickProxy::show(FILES.pick.open(openers.iter().map(|o| o.desc()).collect()));
		let files: Vec<_> = targets.into_iter().map(|(file, _)| file).collect();
		tokio::spawn(async move {
			if let Some(choice) = pick.await {
				Self::open_with(&openers[choice], &opt.cwd, &files);
			}
		});
		succ!();
	}
}

impl OpenDo {
	fn match_and_open(cwd: UrlBuf, targets: Vec<(File, &str)>) {
		let mut openers: HashMap<_, Vec<_>> = Default::default();
		for (file, mime) in targets {
			if let Some(open) = FILES.open.matches(&file, mime)
				&& let Some(opener) = FILES.opener.first(&open)
			{
				openers.entry(opener).or_default().push(file);
			}
		}
		for (opener, files) in openers {
			Self::open_with(&opener, &cwd, &files);
		}
	}

	fn open_with(opener: &OpenerRule, cwd: &UrlBuf, files: &[File]) {
		let size = if opener.spread { files.len().max(1) } else { 1 };
		for files in files.chunks(size) {
			TasksProxy::process_open(ShellOpt {
				cwd:    cwd.clone(),
				cmd:    Splatter::new(files).splat(&opener.run),
				block:  opener.block,
				orphan: opener.orphan,
			});
		}
	}
}
