# -*- Mode: Meson; indent-tabs-mode: nil; tab-width: 2 -*-
#
# SPDX-License-Identifier: GPL-3.0-or-later
# SPDX-FileCopyrightText: Michael Terry

libdeja = shared_library(
  'deja',
  'Backend.vala',
  'BackendAuto.vala',
  'BackendDrive.vala',
  'BackendFile.vala',
  'BackendGoogle.vala',
  'BackendLocal.vala',
  'BackendMicrosoft.vala',
  'BackendOAuth.vala',
  'BackendRclone.vala',
  'BackendRemote.vala',
  'BackendUnsupported.vala',
  'BackendWatcher.vala',
  'CommonUtils.vala',
  'DirHandling.vala',
  'FileTree.vala',
  'FilteredSettings.vala',
  'InstallEnv.vala',
  'InstallEnvFlatpak.vala',
  'InstallEnvSnap.vala',
  'LogObscurer.vala',
  'MountManager.vala',
  'Network.vala',
  'Operation.vala',
  'OperationBackup.vala',
  'OperationFiles.vala',
  'OperationMount.vala',
  'OperationRestore.vala',
  'OperationStatus.vala',
  'OperationVerify.vala',
  'OperationWatcher.vala',
  'Rclone.vala',
  'RecursiveDelete.vala',
  'RecursiveMove.vala',
  'RecursiveOp.vala',
  'ToolJob.vala',
  'ToolPlugin.vala',
  'ToolSupport.vala',
  'borg/BorgInstance.vala',
  'borg/BorgJob.vala',
  'borg/BorgPlugin.vala',
  'duplicity/DuplicityInstance.vala',
  'duplicity/DuplicityJob.vala',
  'duplicity/DuplicityLogger.vala',
  'duplicity/DuplicityPlugin.vala',
  'libtool/ToolInstance.vala',
  'libtool/ToolJobChain.vala',
  'libtool/ToolJoblet.vala',
  'restic/ResticInstance.vala',
  'restic/ResticJob.vala',
  'restic/ResticLogger.vala',
  'restic/ResticPlugin.vala',
  dependencies: [
    gio_dep,
    gio_unix_dep,
    json_dep,
    packagekit_dep,
    secret_dep,
    soup_dep,
  ],
  install: true,
  install_dir: pkglibdir,
)

libdeja_inc = include_directories('.')


# FUSE SUPPORT

# See comments in ./fusermount for why we install a fusermount wrapper
configure_file(
  configuration: {'FUSERMOUNT_CMD': get_option('fusermount_command')},
  input: 'find-fusermount',
  install: true,
  install_dir: pkglibexecdir,
  install_mode: 'rwxr-xr-x',
  output: 'deja-dup-find-fusermount',
)

configure_file(
  configuration: {'PKG_LIBEXEC_DIR': pkglibexecdir},
  input: 'fusermount',
  install: true,
  install_dir: pkglibexecdir,
  install_mode: 'rwxr-xr-x',
  output: 'fusermount',
)

# And because restic might one day call fusermount3 instead of fusermount,
# we install a symlink for that eventuality.
install_symlink(
  'fusermount3',
  install_dir: pkglibexecdir,
  pointing_to: 'fusermount',
)


subdir('tests')
