# -*- Mode: Meson; indent-tabs-mode: nil; tab-width: 2 -*-
#
# SPDX-License-Identifier: GPL-3.0-or-later
# SPDX-FileCopyrightText: Michael Terry

# Before 0.56.1, these vala bindings were kept in the main gtk4 vapi
gtk_target_deps = []
if vala.version().version_compare('>= 0.56.1')
  gtk_target_deps = [gtk_wayland_dep, gtk_x11_dep]
endif


deja_dup = executable(
  'deja-dup',
  'ActionDialog.vala',
  'BasicNavigationPage.vala',
  'Background.vala',
  'Browser.vala',
  'BrowserPage.vala',
  'ConfigAutoBackupRow.vala',
  'ConfigComboRow.vala',
  'ConfigDeleteRow.vala',
  'ConfigExcludeFolderGroup.vala',
  'ConfigFolderGroup.vala',
  'ConfigFolderPage.vala',
  'ConfigFolderRow.vala',
  'ConfigIncludeFolderGroup.vala',
  'ConfigLocationGroup.vala',
  'ConfigLocationRow.vala',
  'ConfigPeriodRow.vala',
  'ConfigResticRow.vala',
  'DebugInfo.vala',
  'DynamicPreferencesGroup.vala',
  'FileStore.vala',
  'FirstBackupDialog.vala',
  'FolderChooserButton.vala',
  'HeaderBar.vala',
  'HelpButton.vala',
  'main.vala',
  'MainWindow.vala',
  'Notifications.vala',
  'OperationBanner.vala',
  'OperationLauncher.vala',
  'OperationStatusPage.vala',
  'OperationWrapper.vala',
  'OverviewPage.vala',
  'OverviewToolbarView.vala',
  'PassphraseDialog.vala',
  'PrimaryMenuButton.vala',
  'RecentBackupRow.vala',
  'RestoreFileTester.vala',
  'RestoreLocationDialog.vala',
  'RestoreTargetDialog.vala',
  'RestoreTargetWarningButton.vala',
  'RestoreToolbarView.vala',
  'SavePasswordRow.vala',
  'ServerAddressHelp.vala',
  'SnapshotsPage.vala',
  'SwitchRow.vala',
  'TimeCombo.vala',
  'TooltipBox.vala',
  'WelcomePage.vala',
  'WidgetUtils.vala',
  resources,
  dependencies: [
    adwaita_dep,
    gio_unix_dep,
    gtk_dep,
    gtk_target_deps,
    packagekit_dep,
    secret_dep,
  ],
  include_directories: [libdeja_inc],
  install: true,
  install_rpath: pkglibdir,
  link_with: [libdeja],
  vala_args: [
    '--gresourcesdir=@0@/data/ui'.format(meson.project_source_root()),
  ],
)
