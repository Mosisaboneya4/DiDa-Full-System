import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getDrivers, getBuses, assignDriverToBus } from '../../api/operator';
import {
  Alert,
  Avatar,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  Field,
  LoadingState,
  SearchInput,
  Select,
  SortableTh,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Tr,
} from '../../components/ui';
import {
  BusIcon,
  CheckIcon,
  IdCardIcon,
  RouteIcon,
  UsersIcon,
} from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const money = (value) => `ETB ${Number(value || 0).toFixed(2)}`;

const AssignDriver = () => {
  const [drivers, setDrivers] = useState([]);
  const [buses, setBuses] = useState([]);
  const [selectedDriver, setSelectedDriver] = useState('');
  const [selectedBus, setSelectedBus] = useState('');
  const [loading, setLoading] = useState(true);
  const [assigning, setAssigning] = useState(false);
  const [status, setStatus] = useState(null);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'plateNumber', direction: 'asc' });

  const loadData = async ({ initial = false } = {}) => {
    try {
      const [driversRes, busesRes] = await Promise.all([getDrivers(), getBuses()]);
      if (driversRes.success) setDrivers(driversRes.data);
      if (busesRes.success) setBuses(busesRes.data);
    } catch (error) {
      console.error('Failed to fetch data:', error);
      setStatus({ tone: 'error', message: 'Could not load drivers and buses.' });
    } finally {
      if (initial) setLoading(false);
    }
  };

  useEffect(() => {
    loadData({ initial: true });
  }, []);

  const handleAssign = async () => {
    if (!selectedDriver || !selectedBus) {
      setStatus({ tone: 'error', message: 'Select both a driver and a bus first.' });
      return;
    }

    setAssigning(true);
    setStatus(null);

    try {
      const response = await assignDriverToBus(selectedDriver, selectedBus);
      if (response.success) {
        setStatus({ tone: 'success', message: response.message || 'Driver assigned successfully.' });
        setSelectedDriver('');
        setSelectedBus('');
        await loadData();
      }
    } catch (error) {
      console.error('Failed to assign driver:', error);
      setStatus({
        tone: 'error',
        message: error.response?.data?.message || 'Failed to assign driver.',
      });
    } finally {
      setAssigning(false);
    }
  };

  const selectedBusDetails = buses.find((bus) => bus._id === selectedBus);
  const selectedDriverDetails = drivers.find((driver) => driver._id === selectedDriver);
  const assignedBuses = buses.filter((bus) => bus.assignedDriverId);

  const search = query.trim().toLowerCase();
  const filteredAssignments = assignedBuses.filter((bus) => {
    const matchesSearch = [
      bus.plateNumber,
      bus.assignedDriverId?.fullName,
      bus.assignedDriverId?.licenseNumber,
      bus.assignedRouteId?.routeName,
    ].some((value) => String(value || '').toLowerCase().includes(search));
    const matchesStatus = statusFilter === 'all' || bus.status === statusFilter;

    return matchesSearch && matchesStatus;
  });

  const sortedAssignments = sortRows(filteredAssignments, sort, {
    plateNumber: (bus) => bus.plateNumber,
    driver: (bus) => bus.assignedDriverId?.fullName || '',
    route: (bus) => bus.assignedRouteId?.routeName || '',
    status: (bus) => bus.status,
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  return (
    <DashboardLayout
      eyebrow="Fleet"
      title="Assign driver"
      description="Pair a driver with a bus. The bus route sets the fare collected on the next NFC tap."
      actions={<Badge tone="neutral">{assignedBuses.length} active assignments</Badge>}
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-6 lg:grid-cols-3">
            <Card className="lg:col-span-2">
              <CardHeader
                title="New assignment"
                description="A driver can only operate one bus at a time. Moving a driver releases their previous bus."
              />
              <div className="space-y-5 px-5 py-5">
                {status && <Alert tone={status.tone}>{status.message}</Alert>}

                <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                  <Field label="Driver" htmlFor="driver">
                    <Select
                      id="driver"
                      value={selectedDriver}
                      onChange={(event) => setSelectedDriver(event.target.value)}
                    >
                      <option value="">Choose a driver...</option>
                      {drivers.map((driver) => (
                        <option key={driver._id} value={driver._id}>
                          {driver.fullName} ({driver.licenseNumber})
                        </option>
                      ))}
                    </Select>
                  </Field>

                  <Field label="Bus" htmlFor="bus">
                    <Select
                      id="bus"
                      value={selectedBus}
                      onChange={(event) => setSelectedBus(event.target.value)}
                    >
                      <option value="">Choose a bus...</option>
                      {buses.map((bus) => (
                        <option key={bus._id} value={bus._id}>
                          {bus.plateNumber} · {bus.capacity} seats
                          {bus.assignedRouteId ? ` · ${bus.assignedRouteId.routeName}` : ' · No route'}
                        </option>
                      ))}
                    </Select>
                  </Field>
                </div>

                {(selectedBusDetails || selectedDriverDetails) && (
                  <div className="grid grid-cols-1 gap-3 rounded-lg border border-line bg-surface-2 p-4 sm:grid-cols-2">
                    <div className="flex items-start gap-3">
                      <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-md border border-line bg-surface text-muted">
                        <IdCardIcon className="h-4 w-4" />
                      </span>
                      <div className="min-w-0">
                        <p className="text-[11px] font-semibold uppercase tracking-wider text-muted">
                          Driver
                        </p>
                        <p className="mt-0.5 truncate text-sm font-medium text-ink">
                          {selectedDriverDetails?.fullName || 'No driver selected'}
                        </p>
                        <p className="truncate text-xs text-muted">
                          {selectedDriverDetails?.licenseNumber || 'Choose a driver'}
                        </p>
                      </div>
                    </div>

                    <div className="flex items-start gap-3">
                      <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-md border border-line bg-surface text-muted">
                        <BusIcon className="h-4 w-4" />
                      </span>
                      <div className="min-w-0">
                        <p className="text-[11px] font-semibold uppercase tracking-wider text-muted">
                          Bus & route
                        </p>
                        <p className="mt-0.5 truncate font-mono text-sm font-medium text-ink">
                          {selectedBusDetails?.plateNumber || 'No bus selected'}
                        </p>
                        <p className="truncate text-xs text-muted">
                          {selectedBusDetails?.assignedRouteId
                            ? `${selectedBusDetails.assignedRouteId.routeName}${
                                Number.isFinite(Number(selectedBusDetails.assignedRouteId.fareAmount))
                                  ? ` · ${money(selectedBusDetails.assignedRouteId.fareAmount)}`
                                  : ''
                              }`
                            : 'This bus has no route assigned'}
                        </p>
                      </div>
                    </div>
                  </div>
                )}

                <div className="flex flex-wrap items-center justify-between gap-3 border-t border-line pt-4">
                  <p className="text-xs text-muted">
                    Fares are derived from the bus route on the server.
                  </p>
                  <Button
                    onClick={handleAssign}
                    disabled={assigning || !selectedDriver || !selectedBus}
                  >
                    <CheckIcon className="h-4 w-4" />
                    {assigning ? 'Assigning...' : 'Assign driver'}
                  </Button>
                </div>
              </div>
            </Card>

            <Card className="h-fit">
              <CardHeader title="How it works" description="Assignment rules in this console." />
              <ul className="space-y-4 px-5 py-5 text-sm">
                <li className="flex gap-3">
                  <span className="mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full border border-line bg-surface-2 text-muted">
                    <UsersIcon className="h-3.5 w-3.5" />
                  </span>
                  <div>
                    <p className="font-medium text-ink">One bus per driver</p>
                    <p className="mt-0.5 text-xs leading-relaxed text-muted">
                      Assigning a driver to a new bus automatically clears their old assignment.
                    </p>
                  </div>
                </li>
                <li className="flex gap-3">
                  <span className="mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full border border-line bg-surface-2 text-muted">
                    <RouteIcon className="h-3.5 w-3.5" />
                  </span>
                  <div>
                    <p className="font-medium text-ink">Route drives the fare</p>
                    <p className="mt-0.5 text-xs leading-relaxed text-muted">
                      The driver app never sends a fare. The server reads the bus route and charges
                      that amount.
                    </p>
                  </div>
                </li>
                <li className="flex gap-3">
                  <span className="mt-0.5 flex h-6 w-6 shrink-0 items-center justify-center rounded-full border border-line bg-surface-2 text-muted">
                    <BusIcon className="h-3.5 w-3.5" />
                  </span>
                  <div>
                    <p className="font-medium text-ink">No route, no tap</p>
                    <p className="mt-0.5 text-xs leading-relaxed text-muted">
                      Buses without a route cannot verify cards until the authority assigns one.
                    </p>
                  </div>
                </li>
              </ul>
            </Card>
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Current assignments"
              description="Drivers and routes currently linked to each bus."
              actions={
                <div className="flex flex-wrap items-center gap-2">
                  <SearchInput
                    value={query}
                    onChange={(event) => setQuery(event.target.value)}
                    placeholder="Search assignments..."
                    className="w-full sm:w-52"
                  />
                  <TableFilter
                    label="Filter assignments by bus status"
                    value={statusFilter}
                    onChange={(event) => setStatusFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All statuses' },
                      { value: 'Active', label: 'Active' },
                      { value: 'Inactive', label: 'Inactive' },
                    ]}
                  />
                </div>
              }
            />
            {sortedAssignments.length === 0 ? (
              <EmptyState
                icon={<RouteIcon className="h-4 w-4" />}
                title={assignedBuses.length === 0 ? 'No assignments yet' : 'No matching assignments'}
                description={
                  assignedBuses.length === 0
                    ? 'Use the form above to pair a driver with a bus.'
                    : 'Try a different search term or status filter.'
                }
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <SortableTh sortKey="plateNumber" sort={sort} onSort={handleSort}>
                        Bus
                      </SortableTh>
                      <SortableTh sortKey="driver" sort={sort} onSort={handleSort}>
                        Driver
                      </SortableTh>
                      <SortableTh sortKey="route" sort={sort} onSort={handleSort}>
                        Route
                      </SortableTh>
                      <SortableTh sortKey="status" sort={sort} onSort={handleSort}>
                        Status
                      </SortableTh>
                    </tr>
                  </thead>
                  <tbody>
                    {sortedAssignments.map((bus) => (
                      <Tr key={bus._id}>
                        <Td>
                          <div className="flex items-center gap-2.5">
                            <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                              <BusIcon className="h-3.5 w-3.5" />
                            </span>
                            <span className="font-mono text-[13px] font-medium text-ink">
                              {bus.plateNumber}
                            </span>
                          </div>
                        </Td>
                        <Td>
                          <div className="flex items-center gap-2.5">
                            <Avatar
                              name={bus.assignedDriverId?.fullName}
                              className="h-7 w-7 text-[10px]"
                            />
                            <div className="min-w-0">
                              <p className="truncate text-[13px] font-medium text-ink">
                                {bus.assignedDriverId?.fullName || 'Unknown driver'}
                              </p>
                              <p className="truncate text-xs text-muted">
                                {bus.assignedDriverId?.licenseNumber || 'Driver'}
                              </p>
                            </div>
                          </div>
                        </Td>
                        <Td>
                          {bus.assignedRouteId ? (
                            <div className="min-w-0">
                              <p className="truncate text-[13px] text-ink">
                                {bus.assignedRouteId.routeName}
                              </p>
                              <p className="truncate text-xs text-muted">
                                {bus.assignedRouteId.startStop} → {bus.assignedRouteId.endStop}
                              </p>
                            </div>
                          ) : (
                            <span className="text-xs text-muted">No route</span>
                          )}
                        </Td>
                        <Td>
                          <Badge tone={bus.status === 'Active' ? 'green' : 'red'} dot>
                            {bus.status}
                          </Badge>
                        </Td>
                      </Tr>
                    ))}
                  </tbody>
                </Table>
              </TableWrap>
            )}
          </Card>
        </>
      )}
    </DashboardLayout>
  );
};

export default AssignDriver;
