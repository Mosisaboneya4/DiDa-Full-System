import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { createComplaint, getMyComplaints } from '../api/complaints';

const Complaints = () => {
  const [description, setDescription] = useState('');
  const [complaints, setComplaints] = useState([]);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [message, setMessage] = useState('');
  const [error, setError] = useState('');

  const fetchComplaints = async () => {
    try {
      const response = await getMyComplaints();
      if (response.success) setComplaints(response.data);
    } catch (err) {
      console.error('Failed to fetch complaints:', err);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchComplaints();
  }, []);

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setMessage('');

    if (description.trim().length < 5) {
      setError('Please describe the issue in at least 5 characters.');
      return;
    }

    setSubmitting(true);
    try {
      const response = await createComplaint(description.trim());
      if (response.success) {
        setDescription('');
        setMessage('Complaint submitted. The operator will review it.');
        await fetchComplaints();
      }
    } catch (err) {
      setError(err.response?.data?.message || 'Could not submit the complaint.');
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="p-4">
      <h2 className="text-2xl font-bold text-gray-800 mb-1">Help & Complaints</h2>
      <p className="text-sm text-gray-500 mb-6">
        Report a fare, card, or bus issue to the operator.
      </p>

      <div className="bg-white rounded-lg shadow p-6 mb-6">
        {message && (
          <div className="bg-green-100 border border-green-400 text-green-700 px-4 py-3 rounded mb-4">
            {message}
          </div>
        )}
        {error && (
          <div className="bg-red-100 border border-red-400 text-red-700 px-4 py-3 rounded mb-4">
            {error}
          </div>
        )}

        <form onSubmit={handleSubmit}>
          <label htmlFor="description" className="block text-sm font-semibold text-gray-700 mb-2">
            What happened?
          </label>
          <textarea
            id="description"
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            rows={5}
            className="w-full px-3 py-2 border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-primary"
            placeholder="Describe the issue..."
            required
          />
          <button
            type="submit"
            disabled={submitting}
            className="mt-4 w-full bg-primary text-white py-2 px-4 rounded-lg hover:bg-green-700 transition-colors disabled:bg-gray-400"
          >
            {submitting ? 'Submitting...' : 'Submit Complaint'}
          </button>
        </form>
      </div>

      <div className="bg-white rounded-lg shadow p-6">
        <h3 className="font-semibold text-lg text-gray-800 mb-4">My Complaints</h3>
        {loading ? (
          <p className="text-gray-500">Loading...</p>
        ) : complaints.length === 0 ? (
          <p className="text-gray-500">You have not submitted any complaints.</p>
        ) : (
          <div className="space-y-3">
            {complaints.map((complaint) => (
              <div key={complaint._id} className="border-b border-gray-100 last:border-0 py-2">
                <div className="flex justify-between items-start gap-3">
                  <p className="text-sm text-gray-700">{complaint.description}</p>
                  <span className={`text-xs px-2 py-1 rounded-full whitespace-nowrap ${
                    complaint.status === 'Solved'
                      ? 'bg-green-100 text-green-800'
                      : 'bg-yellow-100 text-yellow-800'
                  }`}>
                    {complaint.status}
                  </span>
                </div>
                <p className="text-xs text-gray-400 mt-1">
                  {new Date(complaint.createdAt).toLocaleString()}
                </p>
              </div>
            ))}
          </div>
        )}
      </div>

      <Link to="/home" className="block text-center text-primary text-sm font-semibold mt-6">
        Back to Home
      </Link>
    </div>
  );
};

export default Complaints;
