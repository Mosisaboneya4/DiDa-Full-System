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
  StatCard,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import { BusIcon, IdCardIcon, RouteIcon, UsersIcon } from '../../components/icons';

const Buses = () => {
  const [buses, setBuses] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');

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
  const filteredBuses = buses.filter((bus) =>
    [
      bus.plateNumber,
      bus.status,
      bus.assignedDriverId?.fullName,
      bus.assignedRouteId?.routeName,
    ].some((value) => String(value || '').toLowerCase().includes(search))
  );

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
                <SearchInput
                  value={query}
                  onChange={(event) => setQuery(event.target.value)}
                  placeholder="Search buses..."
                  className="w-full sm:w-64"
                />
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
                      <Th>Bus</Th>
                      <Th>Capacity</Th>
                      <Th>Status</Th>
                      <Th>Driver</Th>
                      <Th>Route</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {filteredBuses.map((bus) => (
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
