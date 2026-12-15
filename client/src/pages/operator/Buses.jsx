import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getBuses } from '../../api/operator';
import {
  Avatar,
  Badge,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  SearchInput,
  SortableTh,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Tr,
} from '../../components/ui';
import { BusIcon, IdCardIcon, RouteIcon, UsersIcon } from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const Buses = () => {
  const [buses, setBuses] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [assignmentFilter, setAssignmentFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'plateNumber', direction: 'asc' });

  useEffect(() => {
    const fetchBuses = async () => {
      try {
        const response = await getBuses();
        if (response.success) {
          setBuses(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch buses:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchBuses();
  }, []);

  const search = query.trim().toLowerCase();
  const filteredBuses = buses.filter((bus) => {
    const matchesSearch = [
      bus.plateNumber,
      bus.status,
      bus.assignedDriverId?.fullName,
      bus.assignedRouteId?.routeName,
    ].some((value) => String(value || '').toLowerCase().includes(search));
    const matchesStatus = statusFilter === 'all' || bus.status === statusFilter;
    const assignment = bus.assignedDriverId ? 'assigned' : 'unassigned';
    const matchesAssignment =
      assignmentFilter === 'all' || assignment === assignmentFilter;

    return matchesSearch && matchesStatus && matchesAssignment;
  });

  const sortedBuses = sortRows(filteredBuses, sort, {
    plateNumber: (bus) => bus.plateNumber,
    capacity: (bus) => Number(bus.capacity || 0),
    status: (bus) => bus.status,
    driver: (bus) => bus.assignedDriverId?.fullName || '',
    route: (bus) => bus.assignedRouteId?.routeName || '',
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  const activeCount = buses.filter((bus) => bus.status === 'Active').length;
  const assignedCount = buses.filter((bus) => bus.assignedDriverId).length;

  return (
    <DashboardLayout
      eyebrow="Fleet"
      title="Buses"
      description="Every vehicle registered to the operator, with its driver and route assignment."
      actions={<Badge tone="neutral">{buses.length} vehicles</Badge>}
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Total buses"
              value={buses.length}
              hint="Registered fleet"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Active"
              value={activeCount}
              hint="Available for service"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Assigned drivers"
              value={assignedCount}
              hint="Vehicles with a driver"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Unassigned"
              value={buses.length - assignedCount}
              hint="Waiting for a driver"
              icon={<UsersIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Fleet roster"
              description={`${filteredBuses.length} of ${buses.length} vehicles`}
              actions={
                <div className="flex flex-wrap items-center gap-2">
                  <SearchInput
                    value={query}
                    onChange={(event) => setQuery(event.target.value)}
                    placeholder="Search buses..."
                    className="w-full sm:w-56"
                  />
                  <TableFilter
                    label="Filter by status"
                    value={statusFilter}
                    onChange={(event) => setStatusFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All statuses' },
                      { value: 'Active', label: 'Active' },
                      { value: 'Inactive', label: 'Inactive' },
                    ]}
                  />
                  <TableFilter
                    label="Filter by driver assignment"
                    value={assignmentFilter}
                    onChange={(event) => setAssignmentFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All assignments' },
                      { value: 'assigned', label: 'Driver assigned' },
                      { value: 'unassigned', label: 'Unassigned' },
                    ]}
                  />
                </div>
              }
            />

            {filteredBuses.length === 0 ? (
              <EmptyState
                icon={<BusIcon className="h-4 w-4" />}
                title={buses.length === 0 ? 'No buses registered' : 'No matching buses'}
                description={
                  buses.length === 0
                    ? 'Buses added by the transport authority will appear here.'
                    : 'Try a different plate number, driver, or route.'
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
                      <SortableTh sortKey="capacity" sort={sort} onSort={handleSort}>
                        Capacity
                      </SortableTh>
                      <SortableTh sortKey="status" sort={sort} onSort={handleSort}>
                        Status
                      </SortableTh>
                      <SortableTh sortKey="driver" sort={sort} onSort={handleSort}>
                        Driver
                      </SortableTh>
                      <SortableTh sortKey="route" sort={sort} onSort={handleSort}>
                        Route
                      </SortableTh>
                    </tr>
                  </thead>
                  <tbody>
                    {sortedBuses.map((bus) => (
                      <Tr key={bus._id}>
                        <Td>
                          <div className="flex items-center gap-3">
                            <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                              <BusIcon className="h-4 w-4" />
                            </span>
                            <div className="min-w-0">
                              <p className="truncate font-mono text-[13px] font-medium text-ink">
                                {bus.plateNumber}
                              </p>
                              <p className="text-xs text-muted">Fleet vehicle</p>
                            </div>
                          </div>
                        </Td>
                        <Td className="whitespace-nowrap text-muted">
                          {bus.capacity} seats
                        </Td>
                        <Td>
                          <Badge tone={bus.status === 'Active' ? 'green' : 'red'} dot>
                            {bus.status}
                          </Badge>
                        </Td>
                        <Td>
                          {bus.assignedDriverId ? (
                            <div className="flex items-center gap-2.5">
                              <Avatar
                                name={bus.assignedDriverId.fullName}
                                className="h-7 w-7 text-[10px]"
                              />
                              <div className="min-w-0">
                                <p className="truncate text-[13px] font-medium text-ink">
                                  {bus.assignedDriverId.fullName}
                                </p>
                                <p className="truncate text-xs text-muted">
                                  {bus.assignedDriverId.licenseNumber || 'Driver'}
                                </p>
                              </div>
                            </div>
                          ) : (
                            <span className="text-xs text-muted">Unassigned</span>
                          )}
                        </Td>
                        <Td>
                          {bus.assignedRouteId ? (
                            <div className="flex items-start gap-2">
                              <RouteIcon className="mt-0.5 h-3.5 w-3.5 shrink-0 text-faint" />
                              <div className="min-w-0">
                                <p className="truncate text-[13px] font-medium text-ink">
                                  {bus.assignedRouteId.routeName}
                                </p>
                                {(bus.assignedRouteId.startStop ||
                                  bus.assignedRouteId.endStop) && (
                                  <p className="truncate text-xs text-muted">
                                    {bus.assignedRouteId.startStop || 'Start'} →{' '}
                                    {bus.assignedRouteId.endStop || 'End'}
                                  </p>
                                )}
                              </div>
                            </div>
                          ) : (
                            <span className="text-xs text-muted">No route</span>
                          )}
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

export default Buses;
