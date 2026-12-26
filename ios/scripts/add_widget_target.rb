#!/usr/bin/env ruby
# frozen_string_literal: true

# Idempotent script to wire the SmenaWidgets WidgetKit extension target into ios/Runner.xcodeproj.
# Safe to run repeatedly on CI before `flutter build ios --release --no-codesign`.

require 'xcodeproj'

project_root = File.expand_path('..', __dir__)
project_path = File.join(project_root, 'Runner.xcodeproj')
widget_name = 'SmenaWidgets'
widget_bundle_id = 'dev.smena.app.SmenaWidgets'
deployment_target = '15.0'
runner_entitlements = 'Runner/Runner.entitlements'
widget_entitlements = "#{widget_name}/#{widget_name}.entitlements"
widget_info_plist = "#{widget_name}/Info.plist"

# Read version from pubspec.yaml if available, fallback to 1.1.0+2
marketing_version = '1.1.0'
build_number = '2'
pubspec_path = File.expand_path('../../pubspec.yaml', __dir__)
if File.exist?(pubspec_path)
  File.foreach(pubspec_path) do |line|
    if (m = line.match(/^version:\s*([0-9]+\.[0-9]+\.[0-9]+)(?:\+([0-9]+))?/))
      marketing_version = m[1]
      build_number = m[2] if m[2]
      break
    end
  end
end

project = Xcodeproj::Project.open(project_path)
runner_target = project.targets.find { |t| t.name == 'Runner' }
raise 'Runner target not found in Runner.xcodeproj' unless runner_target

# 1. Ensure Runner has CODE_SIGN_ENTITLEMENTS set (idempotent)
runner_changed = false
runner_target.build_configurations.each do |config|
  current = config.build_settings['CODE_SIGN_ENTITLEMENTS']
  if current.nil? || current.to_s.strip.empty?
    config.build_settings['CODE_SIGN_ENTITLEMENTS'] = runner_entitlements
    runner_changed = true
  end
end

# Ensure Runner.entitlements file reference exists in Runner group (not in build phases)
runner_group = project.main_group.find_subpath('Runner', false)
if runner_group && runner_group.files.none? { |f| f.path == 'Runner.entitlements' }
  ent_ref = runner_group.new_file('Runner.entitlements')
  ent_ref.last_known_file_type = 'text.plist.entitlements'
  runner_changed = true
end

# 2. Check if SmenaWidgets target already exists
existing_widget = project.targets.find { |t| t.name == widget_name }
if existing_widget
  project.save if runner_changed
  puts "#{widget_name} target already exists — skipping creation."
  exit 0
end

# 3. Create WidgetKit app extension target
widget_target = project.new_target(
  :app_extension,
  widget_name,
  :ios,
  deployment_target,
  project.products_group,
  :swift
)

# Record TargetAttributes metadata matching Xcode
project.root_object.attributes['TargetAttributes'] ||= {}
project.root_object.attributes['TargetAttributes'][widget_target.uuid] = {
  'CreatedOnToolsVersion' => '15.0'
}

# 4. Create/find SmenaWidgets PBXGroup and attach files
widget_group = project.main_group.find_subpath(widget_name, true)
widget_group.set_path(widget_name)
widget_group.set_source_tree('<group>')

swift_ref = widget_group.new_file('SmenaWidgets.swift')
widget_target.add_file_references([swift_ref])

info_ref = widget_group.new_file('Info.plist')
info_ref.last_known_file_type = 'text.plist.xml'

ent_ref = widget_group.new_file("#{widget_name}.entitlements")
ent_ref.last_known_file_type = 'text.plist.entitlements'

# 5. Link WidgetKit, SwiftUI, and weak-linked AppIntents
widget_target.add_system_framework('WidgetKit')
widget_target.add_system_framework('SwiftUI')

app_intents_ref = widget_target.add_system_framework('AppIntents')
app_intents_bf = widget_target.frameworks_build_phase.files.find { |f| f.file_ref == app_intents_ref }
if app_intents_bf
  app_intents_bf.settings = { 'ATTRIBUTES' => ['Weak'] }
end

# 6. Ensure Debug, Release, and Profile configurations exist on SmenaWidgets
project.build_configuration_list.build_configurations.each do |proj_cfg|
  next if widget_target.build_configurations.any? { |c| c.name == proj_cfg.name }

  new_cfg = project.new(Xcodeproj::Project::Object::XCBuildConfiguration)
  new_cfg.name = proj_cfg.name
  release_cfg = widget_target.build_configurations.find { |c| c.name == 'Release' }
  new_cfg.build_settings = release_cfg ? release_cfg.build_settings.dup : {}
  widget_target.build_configuration_list.build_configurations << new_cfg
end

# Apply build settings to ALL configurations of SmenaWidgets
widget_target.build_configurations.each do |config|
  settings = config.build_settings
  settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
  settings['PRODUCT_BUNDLE_IDENTIFIER'] = widget_bundle_id
  settings['INFOPLIST_FILE'] = widget_info_plist
  settings['CODE_SIGN_ENTITLEMENTS'] = widget_entitlements
  settings['IPHONEOS_DEPLOYMENT_TARGET'] = deployment_target
  settings['SWIFT_VERSION'] = '5.0'
  settings['TARGETED_DEVICE_FAMILY'] = '1,2'
  settings['GENERATE_INFOPLIST_FILE'] = 'NO'
  settings['SKIP_INSTALL'] = 'YES'
  settings['LD_RUNPATH_SEARCH_PATHS'] = [
    '$(inherited)',
    '@executable_path/Frameworks',
    '@executable_path/../../Frameworks'
  ]
  settings['MARKETING_VERSION'] = marketing_version
  settings['CURRENT_PROJECT_VERSION'] = build_number
  settings['FLUTTER_BUILD_NAME'] = marketing_version
  settings['FLUTTER_BUILD_NUMBER'] = build_number
  settings['CODE_SIGN_STYLE'] = 'Automatic'
  settings['CODE_SIGNING_ALLOWED'] = 'NO'
  settings['CODE_SIGNING_REQUIRED'] = 'NO'
  settings['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  settings['CLANG_ENABLE_MODULES'] = 'YES'
  settings['ENABLE_USER_SCRIPT_SANDBOXING'] = 'NO'
  settings['VERSIONING_SYSTEM'] = 'apple-generic'

  if config.name == 'Debug'
    settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS'] = 'DEBUG'
    settings['SWIFT_OPTIMIZATION_LEVEL'] = '-Onone'
  else
    settings['SWIFT_OPTIMIZATION_LEVEL'] = '-O'
  end
end

# 7. Add SmenaWidgets dependency to Runner
runner_target.add_dependency(widget_target)

# 8. Create 'Embed App Extensions' copy-files phase on Runner (before Thin Binary)
embed_phase = runner_target.build_phases.find do |phase|
  phase.is_a?(Xcodeproj::Project::Object::PBXCopyFilesBuildPhase) &&
    phase.name == 'Embed App Extensions'
end

unless embed_phase
  embed_phase = project.new(Xcodeproj::Project::Object::PBXCopyFilesBuildPhase)
  embed_phase.name = 'Embed App Extensions'
  embed_phase.dst_path = ''
  embed_phase.dst_subfolder_spec = '13' # PlugIns directory

  thin_index = runner_target.build_phases.index do |phase|
    phase.respond_to?(:name) && phase.name == 'Thin Binary'
  end
  if thin_index
    runner_target.build_phases.insert(thin_index, embed_phase)
  else
    runner_target.build_phases << embed_phase
  end
end

already_embedded = embed_phase.files.any? do |bf|
  bf.file_ref == widget_target.product_reference
end

unless already_embedded
  build_file = embed_phase.add_file_reference(widget_target.product_reference, true)
  build_file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
end

project.save
puts "Added #{widget_name} (#{widget_bundle_id}, v#{marketing_version}+#{build_number}) to #{project_path}"
