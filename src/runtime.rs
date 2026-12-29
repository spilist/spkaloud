use anyhow::{Context, Result, ensure};
use serde_json::json;
use sha2::{Digest, Sha256};
use std::{
    env, fs,
    os::unix::fs::PermissionsExt,
    path::{Path, PathBuf},
    process::Command,
};

pub fn korean() -> bool {
    let locale = ["LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .filter_map(|key| env::var(key).ok())
        .find(|s| !s.is_empty())
        .unwrap_or_default();
    locale.split(['_', '-', '.']).next() == Some("ko")
}

pub fn executable() -> Result<PathBuf> {
    Ok(env::current_exe()?.canonicalize()?)
}

pub fn sibling(name: &str) -> Result<Command> {
    Ok(Command::new(executable()?.with_file_name(name)))
}

pub fn bundle(cli: &Path) -> Option<&Path> {
    cli.ancestors()
        .nth(3)
        .filter(|p| p.extension().is_some_and(|s| s == "app"))
}

pub struct Build {
    pub id: String,
    binaries: [PathBuf; 2],
    stamp: String,
}

impl Build {
    pub fn current() -> Result<Self> {
        let cli = executable()?;
        let helper = cli.with_file_name("spka-capture");
        let meta = helper
            .symlink_metadata()
            .context("Install the complete spkaloud build")?;
        ensure!(
            meta.is_file() && meta.permissions().mode() & 0o111 != 0,
            "Expected an executable capture helper from the same build"
        );
        let binaries = [cli, helper];
        let stamp = crate::archive::revision(binaries.each_ref().map(PathBuf::as_path))?;
        let mut build = Sha256::new();
        for path in &binaries {
            let mut hash = Sha256::new();
            std::io::copy(&mut fs::File::open(path)?, &mut hash)?;
            build.update(hash.finalize());
        }
        let build = Self {
            id: format!("{:x}", build.finalize()),
            binaries,
            stamp,
        };
        build.check()?;
        Ok(build)
    }

    pub fn check(&self) -> Result<()> {
        ensure!(
            crate::archive::revision(self.binaries.each_ref().map(PathBuf::as_path))? == self.stamp,
            "The spkaloud build changed. Restart the command to use the new build"
        );
        Ok(())
    }
}

pub fn describe(root: &Path) -> Result<()> {
    let build = Build::current()?;
    let cli = &build.binaries[0];
    if let Some(app) = bundle(cli) {
        ensure!(
            Command::new("/usr/bin/codesign")
                .args(["--verify", "--deep", "--strict"])
                .arg(app)
                .status()?
                .success(),
            "Incomplete or modified installation"
        );
    }
    let home = std::path::absolute(root)?;
    let info = json!({
        "version":env!("CARGO_PKG_VERSION"),
        "executable":cli,
        "home":home,
        "build":build.id,
        "capabilities":["stop-on-stdin-eof","saved-annotation-ms","annotation-outcomes","review-all","review-user-notes","export-if-revision","review-if-revision","compare-if-revision","compare-manifest-revisions","open-if-revision","transcribe-adapter",crate::transcribe::CAPABILITY]
    });
    println!("{info}");
    Ok(())
}
