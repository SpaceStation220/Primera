/**
 * # NTNet Receiver Component
 *
 * Receives data through NTNet.
 */
/obj/item/circuit_component/ntnet_receive
	display_name = "NTNet Receiver"
	desc = "Receives data packages through NTNet. If Encryption Key is set then only signals with the same Encryption Key will be received."
	category = "NTNet"

	circuit_flags = CIRCUIT_FLAG_OUTPUT_SIGNAL //trigger_output

	/// The list type
	var/datum/port/input/option/list_options

	/// Data being received
	var/datum/port/output/data_package

	/// Encryption key
	var/datum/port/input/enc_key

/obj/item/circuit_component/ntnet_receive/populate_options()
	list_options = add_option_port("List Type", GLOB.wiremod_basic_types)

/obj/item/circuit_component/ntnet_receive/populate_ports()
	data_package = add_output_port("Data Package", PORT_TYPE_LIST(PORT_TYPE_ANY))
	enc_key = add_input_port("Encryption Key", PORT_TYPE_STRING)
	RegisterSignal(SSdcs, COMSIG_GLOB_CIRCUIT_NTNET_DATA_SENT, PROC_REF(ntnet_receive))

/obj/item/circuit_component/ntnet_receive/pre_input_received(datum/port/input/port)
	if(port == list_options)
		var/new_datatype = list_options.value
		data_package.set_datatype(PORT_TYPE_LIST(new_datatype))


/obj/item/circuit_component/ntnet_receive/proc/ntnet_receive(obj/item/circuit_component/ntnet_send/source, list/data)
	SIGNAL_HANDLER

	if(!find_functional_ntnet_relay())
		return
	if(data["enc_key"] != enc_key.value)
		return

	var/datum/weakref/ref = data["port"]
	var/datum/port/port = ref?.resolve()
	if(!port || !stationtrauma_comms_local(port.connected_component, src))
		return

	var/datum/circuit_datatype/datatype_handler = data_package.datatype_handler
	if(!datatype_handler?.can_receive_from_datatype(port.datatype))
		return

	var/list/packet = data["data"]
	data_package.set_output((SSmapping.current_map?.space_overmap && islist(packet)) ? snapshot_packet(packet) : packet)
	trigger_output.set_output(COMPONENT_SIGNAL)

/// Detach this receiver's payload so later edits cannot cross a network boundary after departure.
/obj/item/circuit_component/ntnet_receive/proc/snapshot_packet(list/packet)
	var/list/copies = list()
	var/list/pending = list()
	var/list/result = packet_list_copy(packet, copies, pending)
	while(length(pending))
		var/list/source_list = pending[length(pending)]
		pending.len--
		var/list/destination = copies[source_list]
		for(var/i in 1 to length(source_list))
			var/key = source_list[i]
			var/copied_key = islist(key) ? packet_list_copy(key, copies, pending) : key
			destination[i] = copied_key
			if(isnull(key) || isnum(key))
				continue
			var/value = source_list[key]
			if(!isnull(value))
				destination[copied_key] = islist(value) ? packet_list_copy(value, copies, pending) : value
	return result

/// Allocate each list once, including lists used as keys and recursive references.
/obj/item/circuit_component/ntnet_receive/proc/packet_list_copy(list/original, list/copies, list/pending)
	var/list/result = copies[original]
	if(isnull(result))
		result = new /list(length(original))
		copies[original] = result
		pending += list(original)
	return result
