-- Usage (repository root): lua tests/lua/run_all.lua
package.path = 'plugin/LightroomPresetProof.lrdevplugin/?.lua;tests/lua/?.lua;' .. package.path
local allOk = true
for _, name in ipairs { 'test_filename_builder', 'test_strength_validation', 'test_job_planner', 'test_json', 'test_preset_filter', 'test_virtual_copy_plan', 'test_correction_filter', 'test_output_placement', 'test_mask_summary', 'test_preset_groups' } do
	package.loaded.testlib = nil
	local ok, result = pcall( require, name )
	if not ok then
		print( 'ERROR ' .. name .. ': ' .. tostring( result ) )
		allOk = false
	elseif result ~= true then
		allOk = false
	end
end
print( allOk and 'ALL TESTS PASSED' or 'SOME TESTS FAILED' )
os.exit( allOk and 0 or 1 )
