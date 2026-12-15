# Ajoute au projet Xcode de SafeLink les extensions du lot i3 (une seule
# fois) : « Vérifier avec SafeLink » (partage) et le widget « Coller et
# vérifier ». À lancer depuis app/ios : ruby ../../tools/ios/extensions.rb
# (gemme xcodeproj ; fonctionne aussi sous Linux).
require 'xcodeproj'

project = Xcodeproj::Project.open('Runner.xcodeproj')
app = project.targets.find { |t| t.name == 'Runner' }
extension_config = project.main_group.find_subpath('Flutter', false).files.find { |f| f.path == 'Extension.xcconfig' } ||
  project.main_group.find_subpath('Flutter', false).new_reference('Extension.xcconfig')

EXTENSIONS = [
  { name: 'Partage', bundle: 'com.fasosoft.safelink.partage', sources: ['ShareViewController.swift'],
    extra: { 'APPLICATION_EXTENSION_API_ONLY' => 'NO' } },
  { name: 'Widget', bundle: 'com.fasosoft.safelink.widget', sources: ['SafeLinkWidget.swift'],
    extra: { 'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME' => '' } },
].freeze

embed = app.copy_files_build_phases.find { |p| p.name == 'Embed Foundation Extensions' }
unless embed
  embed = app.new_copy_files_build_phase('Embed Foundation Extensions')
  embed.dst_subfolder_spec = '13'
  # Avant les scripts de Flutter (sinon Xcode signale un cycle).
  app.build_phases.delete(embed)
  first_script = app.build_phases.index { |p| p.is_a?(Xcodeproj::Project::Object::PBXShellScriptBuildPhase) }
  app.build_phases.insert(first_script || app.build_phases.size, embed)
end

EXTENSIONS.each do |spec|
  next if project.targets.any? { |t| t.name == spec[:name] }
  target = project.new_target(:app_extension, spec[:name], :ios, '15.0', nil, :swift)
  group = project.main_group.find_subpath(spec[:name], true)
  group.set_source_tree('<group>')
  group.set_path(spec[:name])
  spec[:sources].each { |file| target.source_build_phase.add_file_reference(group.new_reference(file)) }
  group.new_reference('Info.plist')
  unless target.build_configurations.any? { |c| c.name == 'Profile' }
    target.add_build_configuration('Profile', :release)
  end
  target.build_configurations.each do |config|
    config.base_configuration_reference = extension_config
    settings = config.build_settings
    settings['INFOPLIST_FILE'] = "#{spec[:name]}/Info.plist"
    settings['PRODUCT_BUNDLE_IDENTIFIER'] = spec[:bundle]
    settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
    settings['SWIFT_VERSION'] = '5.0'
    settings['TARGETED_DEVICE_FAMILY'] = '1'
    settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
    settings['GENERATE_INFOPLIST_FILE'] = 'NO'
    settings['SKIP_INSTALL'] = 'YES'
    settings['CODE_SIGN_STYLE'] = 'Automatic'
    settings['CURRENT_PROJECT_VERSION'] = '$(FLUTTER_BUILD_NUMBER)'
    settings['MARKETING_VERSION'] = '$(FLUTTER_BUILD_NAME)'
    settings['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
    spec[:extra].each { |k, v| v.empty? ? settings.delete(k) : settings[k] = v }
  end
  app.add_dependency(target)
  build_file = embed.add_file_reference(target.product_reference, true)
  build_file.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
end

project.save
# xcodeproj réécrit ce commentaire, que l'outil Flutter cherche tel quel.
path = 'Runner.xcodeproj/project.pbxproj'
text = File.read(path).gsub('XCLocalSwiftPackageReference "FlutterGeneratedPluginSwiftPackage" */',
                            'XCLocalSwiftPackageReference "Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage" */')
File.write(path, text)
puts 'Extensions : à jour.'
